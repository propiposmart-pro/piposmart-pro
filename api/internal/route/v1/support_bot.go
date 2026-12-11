package v1

import (
	"context"
	"fmt"
	"strings"
	"time"
	"unicode"
	"unicode/utf8"

	"piposmart/internal/config"
	"piposmart/internal/model"
	"piposmart/internal/thirdparty/fonnte"
	"piposmart/internal/utils"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

// Alur sapaan otomatis Chat CS. Setiap sesi baru dimulai dengan sapaan, lalu
// user memilih topik dan sub-topik, menulis kendalanya, dan bot menyerahkan
// percakapan ke CS. Selama itu grup WhatsApp CS sudah diberi tahu, jadi CS
// punya waktu untuk bersiap membalas.

const (
	botStepTopic    = "topic"
	botStepSub      = "sub"
	botStepDescribe = "describe"
	botStepHandoff  = "handoff"
	botStepDone     = "done"

	// Opsi untuk kembali ke pilihan topik bila user salah pilih.
	supportChangeTopic = "Ganti topik"
	// Opsi untuk kembali satu langkah ke pertanyaan sebelumnya.
	supportBack = "Kembali"

	// Sesi yang diam 30 menit (dan tidak sedang menunggu balasan CS) ditutup,
	// jadi kunjungan berikutnya mulai lagi dari sapaan.
	supportIdleTimeout = 30 * time.Minute
)

var supportTopicOrder = []string{
	"Akun & Login",
	"Transaksi & Nota",
	"Pembayaran & Membership",
	"Printer & Perangkat",
	"Inventory",
	"Lainnya",
}

var supportSubTopics = map[string][]string{
	"Akun & Login":            {"Tidak bisa masuk / lupa password", "Ganti nomor HP atau email", "Kelola karyawan & akses", "Lainnya"},
	"Transaksi & Nota":        {"Transaksi tidak tersimpan", "Nota tidak terkirim atau salah", "Edit / batalkan transaksi", "Lainnya"},
	"Pembayaran & Membership": {"Pembayaran gagal", "Paket belum aktif", "Tagihan atau invoice", "Lainnya"},
	"Printer & Perangkat":     {"Printer tidak terhubung", "Hasil cetak tidak sesuai", "Aplikasi error atau lambat", "Lainnya"},
	"Inventory":               {"Stok tidak sesuai", "Tambah atau edit barang", "Laporan inventory", "Lainnya"},
}

// expireIdleSupport menutup sesi yang diam lebih dari 30 menit dan pesan
// terakhirnya dari CS/bot (user tidak sedang menunggu jawaban).
func expireIdleSupport(db *gorm.DB) {
	db.Exec(`UPDATE support_conversations sc
		JOIN support_messages sm ON sm.id = sc.last_message_id
		SET sc.closed = 1
		WHERE sc.closed = 0 AND sm.from_support = 1 AND sm.created_at < ?`,
		time.Now().Add(-supportIdleTimeout))
}

func (h supportChat) addBotMessage(tx *gorm.DB, thread *model.SupportConversation, body string, options []string) error {
	msg := model.SupportMessage{
		ConversationID: thread.ID,
		SenderID:       "bot",
		FromSupport:    true,
		FromBot:        true,
		Body:           body,
		Options:        options,
	}
	if err := tx.Create(&msg).Error; err != nil {
		return err
	}
	thread.LastMessageID = msg.ID
	thread.SupportReadID = msg.ID
	return nil
}

func supportAccountName(db *gorm.DB, accountID string) (string, string) {
	var user model.User
	if err := db.Select("usr_nama, usr_nohp").First(&user, "usr_id = ?", accountID).Error; err != nil {
		return "Pengguna", ""
	}
	phone := ""
	if user.NoHP != nil {
		phone = *user.NoHP
	}
	return strings.TrimSpace(user.Nama), phone
}

// start membuka sesi chat yang masih aktif, atau membuat sesi baru yang
// diawali sapaan dan pilihan topik.
func (h supportChat) start(c *gin.Context) {
	db := h.db.WithContext(c.Request.Context())
	expireIdleSupport(db)
	actor := c.GetString("actor_id")
	var thread model.SupportConversation
	err := db.Transaction(func(tx *gorm.DB) error {
		var user model.User
		if err := tx.Select("usr_id, usr_nama").Clauses(clause.Locking{Strength: "UPDATE"}).
			First(&user, "usr_id = ?", actor).Error; err != nil {
			return err
		}
		err := tx.Where("account_id = ? AND closed = ?", actor, false).First(&thread).Error
		if err == nil {
			return nil
		}
		if err != gorm.ErrRecordNotFound {
			return err
		}
		thread = model.SupportConversation{AccountID: actor, BotStep: botStepTopic}
		if err := tx.Create(&thread).Error; err != nil {
			return err
		}
		name := strings.Fields(strings.TrimSpace(user.Nama))
		hello := "Halo! 👋"
		if len(name) > 0 {
			first := []rune(strings.ToLower(name[0]))
			first[0] = unicode.ToUpper(first[0])
			hello = "Halo, " + string(first) + "! 👋"
		}
		if err := h.addBotMessage(tx, &thread, hello+" Selamat datang di Customer Support Piposmart Pro.", nil); err != nil {
			return err
		}
		if err := h.addBotMessage(tx, &thread, "Ada yang bisa kami bantu? Pilih topik di bawah ini, ya.", supportTopicOrder); err != nil {
			return err
		}
		return tx.Save(&thread).Error
	})
	if err != nil {
		supportError(c, err)
		return
	}
	c.JSON(200, gin.H{"conversation_id": thread.ID})
}

func matchOption(input string, options []string) string {
	value := strings.ToLower(strings.TrimSpace(input))
	for _, option := range options {
		if strings.ToLower(option) == value {
			return option
		}
	}
	return ""
}

// advanceBot menjalankan langkah bot berikutnya setelah user mengirim pesan.
// Dipanggil di dalam transaksi kirim pesan.
func (h supportChat) advanceBot(tx *gorm.DB, thread *model.SupportConversation, msg model.SupportMessage) (alert string) {
	body := strings.TrimSpace(msg.Body)
	describePrompt := "Silakan ceritakan kendala atau pertanyaanmu sedetail mungkin. Kamu juga bisa melampirkan foto, tangkapan layar, atau pesan suara."
	// "Kembali" dari langkah ceritakan kendala: tampilkan lagi sub-topik.
	if thread.BotStep == botStepDescribe && strings.EqualFold(body, supportBack) {
		if subs, ok := supportSubTopics[thread.Topic]; ok {
			thread.BotStep = botStepSub
			thread.SubTopic = ""
			_ = h.addBotMessage(tx, thread, "Baik, seputar "+thread.Topic+". Bagian mana yang ingin ditanyakan?", append(append([]string{}, subs...), supportBack))
			return ""
		}
	}
	if (thread.BotStep == botStepSub || thread.BotStep == botStepDescribe) &&
		(strings.EqualFold(body, supportChangeTopic) || strings.EqualFold(body, supportBack)) {
		thread.BotStep = botStepTopic
		thread.Topic, thread.SubTopic = "", ""
		_ = h.addBotMessage(tx, thread, "Oke, silakan pilih topik yang sesuai.", supportTopicOrder)
		return ""
	}
	changeTopic := []string{supportBack}
	if _, ok := supportSubTopics[thread.Topic]; ok && thread.BotStep == botStepSub {
		changeTopic = []string{supportBack, supportChangeTopic}
	}
	// Alert "chat baru" hanya untuk pesan pertama user di sesi ini.
	newAlert := "new"
	if thread.SupportUnread > 1 {
		newAlert = ""
	}
	switch thread.BotStep {
	case botStepTopic:
		topic := matchOption(body, supportTopicOrder)
		if topic == "" {
			// User langsung menulis kendalanya tanpa memilih topik.
			thread.Topic = "Lainnya"
			alert = newAlert
			if utf8.RuneCountInString(body) >= 12 || msg.AttachmentURL != "" {
				h.handoff(tx, thread)
				return newAlert + "+summary"
			}
			thread.BotStep = botStepDescribe
			_ = h.addBotMessage(tx, thread, describePrompt, nil)
			return alert
		}
		thread.Topic = topic
		if subs, ok := supportSubTopics[topic]; ok {
			thread.BotStep = botStepSub
			_ = h.addBotMessage(tx, thread, "Baik, seputar "+topic+". Bagian mana yang ingin ditanyakan?", append(append([]string{}, subs...), supportBack))
		} else {
			thread.BotStep = botStepDescribe
			_ = h.addBotMessage(tx, thread, describePrompt, changeTopic)
		}
		return newAlert
	case botStepSub:
		thread.SubTopic = body
		if len(thread.SubTopic) > 128 {
			thread.SubTopic = string([]rune(thread.SubTopic)[:100])
		}
		thread.BotStep = botStepDescribe
		_ = h.addBotMessage(tx, thread, describePrompt, changeTopic)
		return ""
	case botStepDescribe:
		h.handoff(tx, thread)
		return "summary"
	}
	return ""
}

func (h supportChat) handoff(tx *gorm.DB, thread *model.SupportConversation) {
	thread.BotStep = botStepHandoff
	_ = h.addBotMessage(tx, thread,
		"Terima kasih! 🙏 Pesanmu sudah kami teruskan ke tim Customer Support. "+
			"CS kami akan segera membalas di chat ini.\n\nJam layanan: "+supportHours+".", nil)
}

// supportGroupAlert mengirim pemberitahuan ke grup WhatsApp CS lewat Fonnte.
// Aktif bila FONNTE_SUPPORT_GROUP_ID diisi.
func (h supportChat) supportGroupAlert(thread model.SupportConversation, kind string, description string) {
	groupID := strings.TrimSpace(config.GetEnv("FONNTE_SUPPORT_GROUP_ID", ""))
	if groupID == "" || kind == "" {
		return
	}
	go func() {
		defer utils.Recover("support_group_alert")
		ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
		defer cancel()
		name, phone := supportAccountName(h.db.WithContext(ctx), thread.AccountID)
		who := name
		if phone != "" {
			who += " (" + phone + ")"
		}
		link := ""
		if base := strings.TrimRight(config.GetEnv("ADMIN_WEB_URL", ""), "/"); base != "" {
			link = fmt.Sprintf("\nBuka: %s/support-chat?conversation=%d", base, thread.ID)
		}
		topic := thread.Topic
		if thread.SubTopic != "" {
			topic += " › " + thread.SubTopic
		}
		var lines []string
		if strings.Contains(kind, "new") {
			lines = append(lines, fmt.Sprintf("💬 *Chat CS baru* #%d\nDari: %s\nTopik: %s", thread.ID, who, topic))
		}
		if strings.Contains(kind, "summary") {
			desc := strings.TrimSpace(description)
			if utf8.RuneCountInString(desc) > 300 {
				desc = string([]rune(desc)[:300]) + "…"
			}
			if desc == "" {
				desc = "(lampiran)"
			}
			lines = append(lines, fmt.Sprintf("📝 *Menunggu balasan CS* #%d\nDari: %s\nTopik: %s\nPesan: %s", thread.ID, who, topic, desc))
		}
		message := strings.Join(lines, "\n\n") + link
		if _, err := fonnte.SendGroup(groupID, message); err != nil {
			fmt.Printf("Gagal kirim notifikasi grup CS: %v\n", err)
		}
	}()
}
