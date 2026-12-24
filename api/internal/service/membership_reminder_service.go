package service

import (
	"errors"
	"fmt"
	"log"
	"strings"
	"time"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"
	"piposmart/internal/model"
	"piposmart/internal/notifier"
	"piposmart/internal/utils"
)

// Tahap pengingat: sisa hari sebelum membership/trial berakhir.
var membershipReminderStages = []int{7, 3, 1, 0}

// Pengingat dikirim mulai jam ini (waktu lokal outlet) supaya tidak tengah malam.
const membershipReminderHour = 9

// MembershipReminderService mengirim notifikasi ke owner sebelum masa aktif
// membership (atau trial) sebuah outlet berakhir.
type MembershipReminderService struct{ db *gorm.DB }

func NewMembershipReminderService(db *gorm.DB) *MembershipReminderService {
	return &MembershipReminderService{db: db}
}

func (s *MembershipReminderService) Start() {
	go func() {
		time.Sleep(30 * time.Second)
		s.runSweep(time.Now())
		ticker := time.NewTicker(15 * time.Minute)
		defer ticker.Stop()
		for range ticker.C {
			s.runSweep(time.Now())
		}
	}()
}

// membershipExpiry: masa aktif yang berlaku — paket berbayar bila ada, kalau
// tidak masa trial. isTrial menandai yang kedua.
func membershipExpiry(o model.Outlet) (time.Time, bool) {
	if o.PlanCode != nil && *o.PlanCode != "" && o.PlanExpiresAt != nil {
		return *o.PlanExpiresAt, false
	}
	return o.TrialExpiresAt, true
}

// reminderStage mengembalikan tahap yang jatuh tempo (sisa hari kalender di
// zona outlet) atau -1 bila tidak ada.
func reminderStage(now, expires time.Time, loc *time.Location) int {
	if loc == nil {
		loc = time.Local
	}
	n, e := now.In(loc), expires.In(loc)
	if !e.After(n) || n.Hour() < membershipReminderHour {
		return -1
	}
	today := time.Date(n.Year(), n.Month(), n.Day(), 0, 0, 0, 0, loc)
	endDay := time.Date(e.Year(), e.Month(), e.Day(), 0, 0, 0, 0, loc)
	left := int(endDay.Sub(today).Hours() / 24)
	for _, st := range membershipReminderStages {
		if left == st {
			return st
		}
	}
	return -1
}

func (s *MembershipReminderService) runSweep(now time.Time) {
	defer utils.Recover("membership_reminder")

	horizon := now.AddDate(0, 0, 8)
	var outlets []model.Outlet
	err := s.db.
		Where("ot_status = ?", 1).
		Where("(ot_plan IS NOT NULL AND ot_plan <> '' AND ot_plan_expires_at > ? AND ot_plan_expires_at <= ?) OR "+
			"((ot_plan IS NULL OR ot_plan = '') AND ot_trial_at > ? AND ot_trial_at <= ?)",
			now, horizon, now, horizon).
		Find(&outlets).Error
	if err != nil {
		log.Printf("membership reminder gagal mengambil outlet: %v", err)
		return
	}
	for _, o := range outlets {
		if err := s.remind(o, now); err != nil {
			log.Printf("membership reminder outlet %s gagal: %v", o.ID, err)
		}
	}
}

func (s *MembershipReminderService) remind(o model.Outlet, now time.Time) error {
	expires, trial := membershipExpiry(o)
	loc := o.GetLocation()
	stage := reminderStage(now, expires, loc)
	if stage < 0 {
		return nil
	}
	rec := model.MembershipReminder{
		OutletID:  o.ID,
		ExpiresOn: expires.In(loc).Format("2006-01-02"),
		Stage:     stage,
	}
	res := s.db.Clauses(clause.OnConflict{DoNothing: true}).Create(&rec)
	if res.Error != nil {
		return res.Error
	}
	if res.RowsAffected == 0 {
		return nil // sudah pernah dikirim
	}

	what := "Membership"
	if trial {
		what = "Masa trial"
	} else if o.PlanCode != nil {
		var plan model.Plan
		if err := s.db.Select("pl_code, pl_nama").Where("pl_code = ?", *o.PlanCode).
			First(&plan).Error; err == nil && plan.Nama != "" {
			what = "Paket " + plan.Nama
		} else if err != nil && !errors.Is(err, gorm.ErrRecordNotFound) {
			return err
		}
	}
	outletName := strings.TrimSpace(o.Nama)
	if outletName == "" {
		outletName = o.ID
	}
	title, msg := membershipReminderText(what, outletName, stage, expires.In(loc))
	return notifier.CreateOwnerNotification(s.db, o, "MEMBERSHIP", title, msg, map[string]interface{}{
		"action":            "membership",
		"target":            "membership",
		"cta_label":         "Perpanjang",
		"notification_type": "membership_expiry_reminder",
		"reminder_stage":    stage,
	})
}

func membershipReminderText(what, outlet string, stage int, end time.Time) (string, string) {
	until := end.Format("02-01-2006 15:04")
	switch stage {
	case 0:
		return what + " berakhir hari ini",
			fmt.Sprintf("%s outlet %s berakhir hari ini pukul %s. Setelah itu transaksi dibatasi. Perpanjang sekarang supaya tidak terganggu.",
				what, outlet, end.Format("15:04"))
	case 1:
		return what + " berakhir besok",
			fmt.Sprintf("%s outlet %s berakhir besok (%s). Perpanjang sekarang supaya transaksi tidak dibatasi.", what, outlet, until)
	default:
		return fmt.Sprintf("%s berakhir %d hari lagi", what, stage),
			fmt.Sprintf("%s outlet %s berakhir %d hari lagi (%s). Perpanjang lebih awal, sisa harinya tetap terhitung.", what, outlet, stage, until)
	}
}
