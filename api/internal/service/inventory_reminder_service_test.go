package service

import (
	"testing"
	"time"

	"piposmart/internal/model"
)

func TestInventoryReminderSchedule(t *testing.T) {
	loc := time.FixedZone("WIB", 7*3600)
	tests := []struct {
		name    string
		now     time.Time
		setting model.InventorySetting
		due     bool
		period  string
		next    string
	}{
		{
			name:    "daily before schedule",
			now:     time.Date(2026, 10, 19, 8, 30, 0, 0, loc),
			setting: model.InventorySetting{ReminderFrequency: "harian", ReminderHour: 9},
			due:     false, period: "2026-10-19", next: "2026-10-19 09:00",
		},
		{
			name:    "weekly after schedule",
			now:     time.Date(2026, 10, 19, 10, 0, 0, 0, loc),
			setting: model.InventorySetting{ReminderFrequency: "mingguan", ReminderDay: "Senin", ReminderHour: 9},
			due:     true, period: "2026-W43", next: "2026-10-26 09:00",
		},
		{
			name:    "weekly sunday",
			now:     time.Date(2026, 10, 18, 10, 0, 0, 0, loc),
			setting: model.InventorySetting{ReminderFrequency: "mingguan", ReminderDay: "Minggu", ReminderHour: 9},
			due:     true, period: "2026-W42", next: "2026-10-25 09:00",
		},
		{
			name:    "monthly configured day",
			now:     time.Date(2026, 10, 19, 10, 0, 0, 0, loc),
			setting: model.InventorySetting{ReminderFrequency: "bulanan", ReminderDay: "15", ReminderHour: 9},
			due:     true, period: "2026-10", next: "2026-11-15 09:00",
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			due, period, next := inventoryReminderSchedule(tt.now, tt.setting)
			if due != tt.due || period != tt.period || next.Format("2006-01-02 15:04") != tt.next {
				t.Fatalf("got due=%v period=%s next=%s", due, period, next.Format("2006-01-02 15:04"))
			}
		})
	}
}
