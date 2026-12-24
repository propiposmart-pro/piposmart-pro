package service

import (
	"errors"
	"testing"
	"time"

	"piposmart/internal/model"
)

func TestExpiredDailyTxLimit(t *testing.T) {
	db := openSubscriptionTestDB(t)
	now := time.Now()
	svc := NewSubscriptionServiceWith(db, fakeVerifier{}, func() time.Time { return now })

	const expired, active = "SUBTXE", "SUBTXA"
	if err := db.Create(&model.Outlet{ID: expired, UserID: 9300, Nama: expired, TrialExpiresAt: now.AddDate(0, 0, -1)}).Error; err != nil {
		t.Fatal(err)
	}
	if err := db.Create(&model.Outlet{ID: active, UserID: 9301, Nama: active, TrialExpiresAt: now.AddDate(0, 0, 10)}).Error; err != nil {
		t.Fatal(err)
	}
	addTx := func(outlet, id string, at time.Time) {
		t.Helper()
		if err := db.Create(&model.Transaksi{ID: id, OutletID: outlet, CreatedAt: at}).Error; err != nil {
			t.Fatal(err)
		}
	}
	// Transaksi kemarin tidak dihitung.
	addTx(expired, "TXE-OLD", startOfDayWIB(now).Add(-time.Hour))
	for i, id := range []string{"TXE-1", "TXE-2"} {
		addTx(expired, id, startOfDayWIB(now).Add(time.Duration(i+1)*time.Minute))
	}

	acc, err := svc.AccessFor(expired)
	if err != nil {
		t.Fatal(err)
	}
	if acc.DailyTxLimit != 3 || acc.TxToday != 2 || acc.CanTransact {
		t.Fatalf("akses expired salah: %+v", acc)
	}
	if err := svc.EnsureCanTransact(db, expired); err != nil {
		t.Fatalf("transaksi ke-3 harus boleh: %v", err)
	}
	addTx(expired, "TXE-3", startOfDayWIB(now).Add(10*time.Minute))
	if err := svc.EnsureCanTransact(db, expired); !errors.Is(err, ErrDailyTxLimit) {
		t.Fatalf("transaksi ke-4 harus ditolak: %v", err)
	}

	for i := 0; i < 5; i++ {
		addTx(active, "TXA-"+string(rune('a'+i)), now)
	}
	acc, _ = svc.AccessFor(active)
	if acc.DailyTxLimit != 0 {
		t.Fatalf("trial aktif tanpa batas: %+v", acc)
	}
	if err := svc.EnsureCanTransact(db, active); err != nil {
		t.Fatalf("trial aktif harus boleh: %v", err)
	}
}
