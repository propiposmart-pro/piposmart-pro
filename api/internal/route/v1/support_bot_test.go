package v1

import (
	"testing"
	"time"

	"piposmart/internal/model"

	"gorm.io/driver/mysql"
	"gorm.io/gorm"
)

func dryDB(t *testing.T) *gorm.DB {
	t.Helper()
	db, err := gorm.Open(mysql.New(mysql.Config{DSN: "u:p@tcp(127.0.0.1:1)/x", SkipInitializeWithVersion: true}), &gorm.Config{DryRun: true, DisableAutomaticPing: true})
	if err != nil {
		t.Fatal(err)
	}
	return db
}

func TestSupportBotFlow(t *testing.T) {
	h := supportChat{db: dryDB(t)}
	tx := h.db
	thread := model.SupportConversation{ID: 1, BotStep: botStepTopic}

	if alert := h.advanceBot(tx, &thread, model.SupportMessage{Body: "printer & perangkat"}); alert != "new" {
		t.Fatalf("topic pick alert = %q", alert)
	}
	if thread.Topic != "Printer & Perangkat" || thread.BotStep != botStepSub {
		t.Fatalf("after topic: %+v", thread)
	}
	if alert := h.advanceBot(tx, &thread, model.SupportMessage{Body: "Printer tidak terhubung"}); alert != "" || thread.BotStep != botStepDescribe {
		t.Fatalf("after sub: %q %+v", alert, thread)
	}
	if alert := h.advanceBot(tx, &thread, model.SupportMessage{Body: "printer bluetooth tidak muncul"}); alert != "summary" || thread.BotStep != botStepHandoff {
		t.Fatalf("after describe: %q %+v", alert, thread)
	}
	if alert := h.advanceBot(tx, &thread, model.SupportMessage{Body: "halo?"}); alert != "" {
		t.Fatalf("after handoff the bot must stay quiet, got %q", alert)
	}
}

func TestSupportBotDirectQuestion(t *testing.T) {
	h := supportChat{db: dryDB(t)}
	thread := model.SupportConversation{ID: 2, BotStep: botStepTopic}
	alert := h.advanceBot(h.db, &thread, model.SupportMessage{Body: "Nota saya tidak terkirim ke pelanggan"})
	if alert != "new+summary" || thread.BotStep != botStepHandoff || thread.Topic != "Lainnya" {
		t.Fatalf("direct question: %q %+v", alert, thread)
	}
	thread = model.SupportConversation{ID: 3, BotStep: botStepTopic}
	if alert := h.advanceBot(h.db, &thread, model.SupportMessage{Body: "p"}); alert != "new" || thread.BotStep != botStepDescribe {
		t.Fatalf("short unknown input: %q %+v", alert, thread)
	}
}

func TestSupportBotChangeTopic(t *testing.T) {
	h := supportChat{db: dryDB(t)}
	thread := model.SupportConversation{ID: 4, BotStep: botStepTopic}
	h.advanceBot(h.db, &thread, model.SupportMessage{Body: "Akun & Login"})
	h.advanceBot(h.db, &thread, model.SupportMessage{Body: "Lainnya"})
	if thread.BotStep != botStepDescribe {
		t.Fatalf("expected describe, got %+v", thread)
	}
	if alert := h.advanceBot(h.db, &thread, model.SupportMessage{Body: "ganti topik"}); alert != "" || thread.BotStep != botStepTopic || thread.Topic != "" {
		t.Fatalf("change topic: %q %+v", alert, thread)
	}
	h.advanceBot(h.db, &thread, model.SupportMessage{Body: "Inventory"})
	if thread.Topic != "Inventory" || thread.BotStep != botStepSub {
		t.Fatalf("after re-pick: %+v", thread)
	}
}

func TestSupportBotBackStep(t *testing.T) {
	h := supportChat{db: dryDB(t)}
	thread := model.SupportConversation{ID: 5, BotStep: botStepTopic}
	h.advanceBot(h.db, &thread, model.SupportMessage{Body: "Inventory"})
	h.advanceBot(h.db, &thread, model.SupportMessage{Body: "Stok tidak sesuai"})
	h.advanceBot(h.db, &thread, model.SupportMessage{Body: "Kembali"})
	if thread.BotStep != botStepSub || thread.Topic != "Inventory" || thread.SubTopic != "" {
		t.Fatalf("back from describe: %+v", thread)
	}
	h.advanceBot(h.db, &thread, model.SupportMessage{Body: "kembali"})
	if thread.BotStep != botStepTopic || thread.Topic != "" {
		t.Fatalf("back from sub: %+v", thread)
	}
}

func TestSupportInHours(t *testing.T) {
	wib := time.FixedZone("WIB", 7*60*60)
	cases := map[time.Time]bool{
		time.Date(2026, 12, 11, 9, 0, 0, 0, wib):  true,  // Jumat pagi
		time.Date(2026, 12, 11, 17, 0, 0, 0, wib): false, // tutup jam 17.00
		time.Date(2026, 12, 12, 8, 0, 0, 0, wib):  true,  // Sabtu
		time.Date(2026, 12, 13, 10, 0, 0, 0, wib): false, // Minggu
		time.Date(2026, 12, 11, 7, 59, 0, 0, wib): false,
	}
	for at, want := range cases {
		if got := supportInHours(at); got != want {
			t.Errorf("%v: got %v want %v", at, got, want)
		}
	}
}
