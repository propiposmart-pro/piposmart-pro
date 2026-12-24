package service

import (
	"testing"
	"time"
)

func TestReminderStage(t *testing.T) {
	wib := time.FixedZone("WIB", 7*3600)
	at := func(d, h int) time.Time { return time.Date(2026, 12, d, h, 0, 0, 0, wib) }
	end := at(31, 15) // berakhir 31 Des 15:00 WIB

	cases := []struct {
		now  time.Time
		want int
	}{
		{at(24, 10), 7},
		{at(24, 8), -1}, // sebelum jam 09:00
		{at(25, 10), -1},
		{at(28, 10), 3},
		{at(30, 23), 1},
		{at(31, 9), 0},
		{at(31, 16), -1}, // sudah lewat
	}
	for _, c := range cases {
		if got := reminderStage(c.now, end, wib); got != c.want {
			t.Errorf("now %s: stage %d, mau %d", c.now.Format("02 15:04"), got, c.want)
		}
	}
}

func TestMembershipReminderText(t *testing.T) {
	end := time.Date(2026, 12, 31, 15, 0, 0, 0, time.UTC)
	title, msg := membershipReminderText("Paket Basic", "Laundry A", 3, end)
	if title != "Paket Basic berakhir 3 hari lagi" || msg == "" {
		t.Fatalf("judul tidak sesuai: %q", title)
	}
	if title, _ := membershipReminderText("Masa trial", "Laundry A", 0, end); title != "Masa trial berakhir hari ini" {
		t.Fatalf("judul hari H: %q", title)
	}
}
