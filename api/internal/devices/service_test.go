package devices

import (
	"piposmart/internal/model"
	"piposmart/internal/push"
	"encoding/json"
	"fmt"
	"github.com/google/uuid"
	"gorm.io/driver/mysql"
	"gorm.io/gorm"
	"os"
	"strings"
	"testing"
	"time"
)

func TestDeviceSessionsAndMultiDevicePushIntegration(t *testing.T) {
	dsn := os.Getenv("DEVICE_TEST_DSN")
	if dsn == "" {
		t.Skip("DEVICE_TEST_DSN not set")
	}
	db, err := gorm.Open(mysql.Open(dsn), &gorm.Config{})
	if err != nil {
		t.Fatal(err)
	}
	var name string
	db.Raw("SELECT DATABASE()").Scan(&name)
	if name != "piposmart_dev_db" {
		t.Fatal("staging database required")
	}
	tx := db.Begin()
	defer tx.Rollback()
	must := func(err error) {
		t.Helper()
		if err != nil {
			t.Fatal(err)
		}
	}
	suffix := time.Now().UnixNano() % 1000000000
	owner := model.User{Nama: "Device test", Email: fmt.Sprintf("devices-%d@example.invalid", suffix), ReferralCode: fmt.Sprintf("DT%d", suffix), Status: 1}
	must(tx.Create(&owner).Error)
	other := model.User{Nama: "Device control", Email: fmt.Sprintf("control-%d@example.invalid", suffix), ReferralCode: fmt.Sprintf("DC%d", suffix), Status: 1}
	must(tx.Create(&other).Error)
	outlet := model.Outlet{ID: fmt.Sprintf("DT%d", suffix), UserID: owner.ID, Nama: "Device test", TrialExpiresAt: time.Now()}
	must(tx.Create(&outlet).Error)
	outlet2 := model.Outlet{ID: fmt.Sprintf("DU%d", suffix), UserID: owner.ID, Nama: "Other outlet", TrialExpiresAt: time.Now()}
	must(tx.Create(&outlet2).Error)
	actor := fmt.Sprint(owner.ID)
	control := fmt.Sprint(other.ID)
	expiry := time.Now().Add(time.Hour)
	a := Input{InstallationID: uuid.NewString(), Platform: "android", DeviceModel: "Android test", NotificationPermission: "denied", NewLogin: true}
	b := Input{InstallationID: uuid.NewString(), Platform: "ios", DeviceModel: "iPhone test", NotificationPermission: "authorized", NewLogin: true}
	sa, err := Report(tx, actor, "user", outlet.ID, expiry, a)
	must(err)
	sb, err := Report(tx, actor, "user", outlet.ID, expiry, b)
	must(err)
	if sa.ID == sb.ID || !sa.LoginObserved {
		t.Fatal("two devices must create distinct login sessions")
	}
	rows, err := List(tx, owner.ID, "")
	must(err)
	if len(rows.Sessions) != 2 {
		t.Fatal("both devices should be listed")
	}
	empty, err := List(tx, other.ID, "")
	must(err)
	if len(empty.Sessions) != 0 {
		t.Fatal("sessions leaked to another owner")
	}
	a.SessionID = sa.ID
	heartbeat, err := Report(tx, actor, "user", outlet2.ID, expiry.Add(time.Hour), a)
	must(err)
	if heartbeat.ID != sa.ID || heartbeat.SignedInAt.Sub(sa.SignedInAt).Abs() > time.Millisecond {
		t.Fatal("outlet switch/refresh must retain session identity and original login time")
	}
	scoped, err := List(tx, owner.ID, outlet2.ID)
	must(err)
	if len(scoped.Sessions) != 1 || scoped.Sessions[0].ID != sa.ID {
		t.Fatal("outlet scope failed")
	}
	if _, err := Report(tx, control, "user", "", expiry, a); err == nil {
		t.Fatal("another owner updated this session")
	}
	must(End(tx, control, "user", sb.ID))
	var unchanged model.DeviceSession
	must(tx.First(&unchanged, "id = ?", sb.ID).Error)
	if unchanged.LoggedOutAt != nil {
		t.Fatal("another owner ended this session")
	}
	must(End(tx, actor, "user", sb.ID))
	b.SessionID = sb.ID
	if _, err := Report(tx, actor, "user", outlet.ID, expiry, b); err == nil {
		t.Fatal("ended session was revived")
	}
	a.SessionID = ""
	newLogin, err := Report(tx, actor, "user", outlet.ID, expiry, a)
	must(err)
	if newLogin.ID == sa.ID {
		t.Fatal("fresh login reused old session ID")
	}
	var ended model.DeviceSession
	must(tx.First(&ended, "id = ?", sa.ID).Error)
	if ended.LoggedOutAt == nil {
		t.Fatal("same-installation old session was not closed")
	}
	tokenA := "test-a-" + uuid.NewString()
	tokenB := "test-b-" + uuid.NewString()
	tokenA2 := "test-a2-" + uuid.NewString()
	register := func(token, installation, platform string) {
		t.Helper()
		must(push.RegisterToken(tx, push.RegisterTokenInput{Token: token, InstallationID: installation, OutletID: outlet.ID, ActorID: actor, ActorType: "user", Platform: platform}))
	}
	register(tokenA, a.InstallationID, "android")
	register(tokenB, b.InstallationID, "ios")
	var count int64
	must(tx.Model(&model.PushToken{}).Where("pt_outlet = ? AND pt_is_active = 1", outlet.ID).Count(&count).Error)
	if count != 2 {
		t.Fatal("registering iOS disabled Android push")
	}
	register(tokenA2, a.InstallationID, "android")
	must(tx.Model(&model.PushToken{}).Where("pt_outlet = ? AND pt_is_active = 1", outlet.ID).Count(&count).Error)
	if count != 2 {
		t.Fatal("token rotation did not retire only the same installation")
	}
	must(push.DeactivateToken(tx, tokenA2, outlet.ID, control, "user"))
	must(tx.Model(&model.PushToken{}).Where("pt_token = ? AND pt_is_active = 1", tokenA2).Count(&count).Error)
	if count != 1 {
		t.Fatal("another actor disabled this device push")
	}
	must(push.DeactivateToken(tx, tokenA2, outlet.ID, actor, "user"))
	must(tx.Model(&model.PushToken{}).Where("pt_token = ? AND pt_is_active = 1", tokenB).Count(&count).Error)
	if count != 1 {
		t.Fatal("logging out Android disabled iOS push")
	}
	register(tokenA2, a.InstallationID, "android")
	must(End(tx, actor, "user", newLogin.ID))
	must(tx.Model(&model.PushToken{}).Where("pt_token = ? AND pt_is_active = 1", tokenA2).Count(&count).Error)
	if count != 0 {
		t.Fatal("session logout did not deactivate its installation push")
	}
	must(tx.Model(&model.PushToken{}).Where("pt_token = ? AND pt_is_active = 1", tokenB).Count(&count).Error)
	if count != 1 {
		t.Fatal("session logout deactivated another installation")
	}
	rows, err = List(tx, owner.ID, "")
	must(err)
	encoded, err := json.Marshal(rows)
	must(err)
	if strings.Contains(string(encoded), tokenB) {
		t.Fatal("raw push token exposed to admin")
	}
}
