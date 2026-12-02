package service

import (
	"piposmart/internal/utils"
	"fmt"
	"log"
	"strconv"
	"strings"
	"time"

	"piposmart/internal/model"
	"piposmart/internal/notifier"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

type InventoryReminderService struct{ db *gorm.DB }

func NewInventoryReminderService(db *gorm.DB) *InventoryReminderService {
	return &InventoryReminderService{db: db}
}

func (s *InventoryReminderService) Start() {
	go func() {
		time.Sleep(15 * time.Second)
		s.runSweep()
		ticker := time.NewTicker(time.Minute)
		defer ticker.Stop()
		for range ticker.C {
			s.runSweep()
		}
	}()
}

func (s *InventoryReminderService) runSweep() {
	defer utils.Recover("inventory_reminder")

	var settings []model.InventorySetting
	if err := s.db.Where("is_reminder_enabled = ?", true).Find(&settings).Error; err != nil {
		log.Printf("inventory reminder gagal mengambil jadwal: %v", err)
		return
	}
	for _, setting := range settings {
		if err := s.dispatch(setting.OutletID); err != nil {
			log.Printf("inventory reminder outlet %s gagal: %v", setting.OutletID, err)
		}
	}
}

func (s *InventoryReminderService) dispatch(outletID string) error {
	return s.db.Transaction(func(tx *gorm.DB) error {
		var setting model.InventorySetting
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).Where("is_outlet = ?", outletID).First(&setting).Error; err != nil {
			return err
		}
		if !setting.ReminderEnabled {
			return nil
		}
		var outlet model.Outlet
		if err := tx.Where("ot_id = ? AND ot_status = ?", outletID, 1).First(&outlet).Error; err != nil {
			return err
		}
		now := time.Now().In(outlet.GetLocation())
		due, period, next := inventoryReminderSchedule(now, setting)
		updates := map[string]any{"is_next_reminder_at": next}
		if !due || setting.LastReminderPeriod == period {
			return tx.Model(&setting).Updates(updates).Error
		}
		payload := map[string]interface{}{
			"target":            "inventory",
			"cta_label":         "Sesuaikan Stok",
			"notification_type": "inventory_stock_adjustment_reminder",
			"reminder_period":   period,
		}
		if err := notifier.CreateOutletNotification(tx, outletID, "INVENTORY", "Waktunya Sesuaikan Stok", "Cocokkan stok fisik dengan stok di sistem agar data inventory tetap akurat.", payload); err != nil {
			return err
		}
		updates["is_last_reminder_at"] = now
		updates["is_last_reminder_period"] = period
		return tx.Model(&setting).Updates(updates).Error
	})
}

func inventoryReminderSchedule(now time.Time, setting model.InventorySetting) (bool, string, time.Time) {
	hour, minute := setting.ReminderHour, setting.ReminderMinute
	frequency := strings.ToLower(setting.ReminderFrequency)
	var scheduled time.Time
	var period string
	switch frequency {
	case "harian":
		scheduled = time.Date(now.Year(), now.Month(), now.Day(), hour, minute, 0, 0, now.Location())
		period = scheduled.Format("2006-01-02")
	case "bulanan":
		day, err := strconv.Atoi(setting.ReminderDay)
		if err != nil || day < 1 || day > 28 {
			day = 1
		}
		scheduled = time.Date(now.Year(), now.Month(), day, hour, minute, 0, 0, now.Location())
		period = scheduled.Format("2006-01")
	default:
		weekday := inventoryWeekday(setting.ReminderDay)
		startOfWeek := time.Date(now.Year(), now.Month(), now.Day()-int(now.Weekday()-time.Monday+7)%7, 0, 0, 0, 0, now.Location())
		weekdayOffset := (int(weekday) - int(time.Monday) + 7) % 7
		scheduled = startOfWeek.AddDate(0, 0, weekdayOffset).Add(time.Duration(hour)*time.Hour + time.Duration(minute)*time.Minute)
		year, week := scheduled.ISOWeek()
		period = fmt.Sprintf("%04d-W%02d", year, week)
	}
	due := !now.Before(scheduled)
	next := scheduled
	if due {
		switch frequency {
		case "harian":
			next = scheduled.AddDate(0, 0, 1)
		case "bulanan":
			next = scheduled.AddDate(0, 1, 0)
		default:
			next = scheduled.AddDate(0, 0, 7)
		}
	}
	return due, period, next
}

func inventoryWeekday(value string) time.Weekday {
	switch strings.ToLower(strings.TrimSpace(value)) {
	case "selasa":
		return time.Tuesday
	case "rabu":
		return time.Wednesday
	case "kamis":
		return time.Thursday
	case "jumat", "jum'at":
		return time.Friday
	case "sabtu":
		return time.Saturday
	case "minggu":
		return time.Sunday
	default:
		return time.Monday
	}
}
