package service

import (
	"fmt"
	"log"
	"piposmart/internal/utils"
	"strings"
	"time"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"
	"piposmart/internal/config"
	"piposmart/internal/model"
	"piposmart/internal/notifier"
)

type NotifAutomationService struct {
	db       *gorm.DB
	emailSvc *EmailService
	emailSem chan struct{}
}

func NewNotifAutomationService(db *gorm.DB) *NotifAutomationService {
	return &NotifAutomationService{db: db, emailSvc: NewEmailService(), emailSem: make(chan struct{}, 5)}
}

const (
	ruleOnboardingH1 = "LIFECYCLE_ONBOARDING_H1"
	ruleOnboardingH2 = "LIFECYCLE_ONBOARDING_H2"
	ruleOnboardingH3 = "LIFECYCLE_ONBOARDING_H3"
	ruleInactive     = "LIFECYCLE_INACTIVE"
	ruleBirthday     = "CUSTOMER_BIRTHDAY"
	ruleExpiry       = "LANGGANAN_EXPIRE"
)

var defaultLifecycleRules = []model.LifecycleAutomationRule{
	{Key: ruleExpiry, Name: "Membership hampir habis", Description: "Ingatkan owner saat trial atau paket membership outlet mendekati akhir.", IsActive: true, CooldownHours: 48, ThresholdValue: 7, Priority: 100, Title: "Masa aktif outlet segera berakhir", Message: "Masa aktif outletmu segera berakhir. Perpanjang membership agar transaksi dan fitur outlet tetap berjalan.", CTALabel: "Perpanjang", Target: "membership", QuietStartHour: 20, QuietEndHour: 9},
	{Key: ruleOnboardingH1, Name: "Onboarding H+1", Description: "Ajak owner baru kembali membuka dan mencoba aplikasi.", IsActive: true, DelayHours: 24, CooldownHours: 720, Priority: 60, Title: "Yuk, mulai gunakan Piposmart Pro", Message: "Outletmu sudah siap. Buka Piposmart Pro dan kenali fitur yang membantu operasional harianmu.", CTALabel: "Buka Piposmart Pro", Target: "home", QuietStartHour: 20, QuietEndHour: 9},
	// Deprecated: onboarding H+2 tidak lagi dikirim, tetapi rule dipertahankan
	// agar histori pengiriman dan metric lama tetap dapat dibaca.
	{Key: ruleOnboardingH2, Name: "Onboarding H+2", Description: "Ajak owner membuat layanan pertama.", IsActive: false, DelayHours: 48, CooldownHours: 720, Priority: 55, Title: "Siapkan layanan pertamamu", Message: "Tambahkan layanan dan harga agar outletmu siap menerima transaksi.", CTALabel: "Buat Layanan", Target: "service-list", QuietStartHour: 20, QuietEndHour: 9},
	{Key: ruleOnboardingH3, Name: "Onboarding H+3", Description: "Ajak owner mencatat transaksi pertama.", IsActive: true, DelayHours: 72, CooldownHours: 720, Priority: 50, Title: "Catat transaksi pertamamu", Message: "Layananmu sudah siap. Coba buat transaksi pertama untuk mulai memakai Piposmart Pro.", CTALabel: "Mulai Transaksi", Target: "home", QuietStartHour: 20, QuietEndHour: 9},
	{Key: ruleInactive, Name: "Reaktivasi outlet", Description: "Ajak kembali outlet yang tidak bertransaksi beberapa hari.", IsActive: true, DelayHours: 72, CooldownHours: 168, Priority: 40, Title: "Sudah beberapa hari tidak bertemu", Message: "Yuk kembali ke Piposmart Pro dan lanjutkan kelola outletmu dengan lebih praktis.", CTALabel: "Kembali ke Piposmart Pro", Target: "home", QuietStartHour: 20, QuietEndHour: 9},
}

type lifecycleCandidate struct {
	rule                    model.LifecycleAutomationRule
	outlet                  model.Outlet
	sourceEventID, entityID string
	title, message          string
	payload                 map[string]interface{}
}

func (s *NotifAutomationService) Start() {
	if err := s.SeedLifecycleRules(); err != nil {
		log.Printf("lifecycle seed gagal: %v", err)
	}
	go func() {
		time.Sleep(30 * time.Second)
		s.runSweep()
		ticker := time.NewTicker(time.Hour)
		defer ticker.Stop()
		for range ticker.C {
			s.runSweep()
		}
	}()
}
func (s *NotifAutomationService) SeedLifecycleRules() error {
	for _, r := range defaultLifecycleRules {
		if err := s.db.Clauses(clause.OnConflict{DoNothing: true}).Create(&r).Error; err != nil {
			return err
		}
	}
	// Rule yang sudah ada tidak berubah oleh ON CONFLICT DO NOTHING. Sinkronkan
	// perubahan kebijakan yang harus berlaku juga pada instalasi/database lama.
	return s.db.Transaction(func(tx *gorm.DB) error {
		if err := tx.Model(&model.LifecycleAutomationRule{}).
			Where("laru_key = ?", ruleOnboardingH2).
			Update("laru_is_active", false).Error; err != nil {
			return err
		}
		return nil
	})
}
func (s *NotifAutomationService) runSweep() {
	defer utils.Recover("notif_automation")

	s.runBirthdaySweep()
	s.runPayrollDueSweep()
	s.reconcileConversions()
	var rules []model.LifecycleAutomationRule
	if err := s.db.Where("laru_is_active = ?", true).Order("laru_priority DESC").Find(&rules).Error; err != nil {
		log.Printf("lifecycle rules gagal: %v", err)
		return
	}
	for _, r := range rules {
		rows, err := s.candidates(r)
		if err != nil {
			log.Printf("lifecycle %s gagal: %v", r.Key, err)
			continue
		}
		for _, c := range rows {
			s.dispatch(c)
		}
	}
}

func (s *NotifAutomationService) runBirthdaySweep() {
	var outlets []model.Outlet
	if err := s.db.Where("ot_status = ?", 1).Find(&outlets).Error; err != nil {
		log.Printf("birthday scheduler gagal mengambil outlet: %v", err)
		return
	}

	// Kelompokkan outlet yang sedang di jam kirim (08-18 waktu lokal) menurut
	// tanggal lokalnya, supaya pelanggan ulang tahun diambil dengan satu query
	// per kelompok (maks. beberapa zona waktu), bukan satu query per outlet.
	type dayKey struct{ month, day int }
	type group struct {
		now     time.Time
		outlets map[string]model.Outlet
		ids     []string
	}
	groups := map[dayKey]*group{}
	for _, outlet := range outlets {
		now := time.Now().In(outlet.GetLocation())
		if now.Hour() < 8 || now.Hour() >= 18 {
			continue
		}
		k := dayKey{int(now.Month()), now.Day()}
		g := groups[k]
		if g == nil {
			g = &group{now: now, outlets: map[string]model.Outlet{}}
			groups[k] = g
		}
		g.outlets[outlet.ID] = outlet
		g.ids = append(g.ids, outlet.ID)
	}

	for k, g := range groups {
		var customers []model.Pelanggan
		if err := s.db.Where("pl_outlet IN ? AND pl_tanggal_lahir IS NOT NULL AND MONTH(pl_tanggal_lahir) = ? AND DAY(pl_tanggal_lahir) = ?", g.ids, k.month, k.day).Find(&customers).Error; err != nil {
			log.Printf("birthday scheduler gagal mengambil pelanggan: %v", err)
			continue
		}
		if len(customers) == 0 {
			continue
		}

		// Satu query untuk semua ucapan yang sudah terkirim tahun ini.
		sourceIDs := make([]string, 0, len(customers))
		for _, c := range customers {
			sourceIDs = append(sourceIDs, fmt.Sprintf("%s:%d", c.ID, g.now.Year()))
		}
		var sentRows []model.LifecycleAutomationRun
		s.db.Select("lar_outlet", "lar_source_event_id").
			Where("lar_rule_key = ? AND lar_source_event_id IN ? AND lar_status = ?", ruleBirthday, sourceIDs, "sent").
			Find(&sentRows)
		sent := make(map[string]struct{}, len(sentRows))
		for _, r := range sentRows {
			sent[r.OutletID+"|"+r.SourceEventID] = struct{}{}
		}

		for _, customer := range customers {
			outlet := g.outlets[customer.OutletID]
			sourceID := fmt.Sprintf("%s:%d", customer.ID, g.now.Year())
			if _, done := sent[outlet.ID+"|"+sourceID]; done {
				continue
			}
			payload := map[string]interface{}{
				"target": "customer_detail", "entity_id": customer.ID,
				"customer_id": customer.ID, "cta_label": "Lihat Pelanggan",
				"notification_type": "customer_birthday",
			}
			err := notifier.CreateOwnerNotification(s.db, outlet, "PELANGGAN", "Pelanggan berulang tahun", fmt.Sprintf("%s berulang tahun hari ini. Kirim ucapan untuk menjaga hubungan dengan pelanggan.", customer.Nama), payload)
			status, reason := "sent", ""
			if err != nil {
				status, reason = "failed", err.Error()
			}
			run := model.LifecycleAutomationRun{RuleKey: ruleBirthday, OutletID: outlet.ID, SourceEventID: sourceID, Status: status, Reason: reason}
			if createErr := s.db.Create(&run).Error; createErr == nil && status == "sent" {
				s.queueLifecycleEmail(run.ID, outlet, ruleBirthday, "Pelanggan berulang tahun", fmt.Sprintf("%s berulang tahun hari ini. Kirim ucapan untuk menjaga hubungan dengan pelanggan.", customer.Nama), "Lihat Pelanggan")
			}
		}
	}
}

func (s *NotifAutomationService) candidates(r model.LifecycleAutomationRule) ([]lifecycleCandidate, error) {
	switch r.Key {
	case ruleExpiry:
		return s.expiryCandidates(r)
	case ruleOnboardingH1, ruleOnboardingH3:
		return s.onboardingCandidates(r)
	case ruleOnboardingH2:
		return nil, nil
	case ruleInactive:
		return s.inactiveCandidates(r)
	}
	return nil, nil
}

func wrap(r model.LifecycleAutomationRule, os []model.Outlet) []lifecycleCandidate {
	out := make([]lifecycleCandidate, 0, len(os))
	for _, o := range os {
		out = append(out, lifecycleCandidate{rule: r, outlet: o})
	}
	return out
}
func (s *NotifAutomationService) outlets(q *gorm.DB) ([]model.Outlet, error) {
	var rows []model.Outlet
	err := q.Where("ot_status = ?", 1).Find(&rows).Error
	return rows, err
}
func (s *NotifAutomationService) expiryCandidates(r model.LifecycleAutomationRule) ([]lifecycleCandidate, error) {
	now := time.Now()
	until := now.Add(time.Duration(r.ThresholdValue) * 24 * time.Hour)
	// Paket aktif yang segera habis, atau trial (tanpa paket aktif) yang segera habis.
	o, e := s.outlets(s.db.Where(
		"(ot_plan IS NOT NULL AND ot_plan_expires_at BETWEEN ? AND ?) OR ((ot_plan_expires_at IS NULL OR ot_plan_expires_at <= ?) AND ot_trial_at BETWEEN ? AND ?)",
		now, until, now, now, until))
	return wrap(r, o), e
}
func (s *NotifAutomationService) onboardingCandidates(r model.LifecycleAutomationRule) ([]lifecycleCandidate, error) {
	start := time.Now().Add(-time.Duration(r.DelayHours+24) * time.Hour)
	end := time.Now().Add(-time.Duration(r.DelayHours) * time.Hour)
	q := s.db.Where("ot_created BETWEEN ? AND ?", start, end)
	// Outlet yang sudah melakukan aksi target disaring langsung di SQL, bukan
	// dihitung satu per satu di Go.
	switch r.Key {
	case ruleOnboardingH1:
		// Abaikan sesi registrasi pertama; H+1 dianggap berhasil bila owner
		// benar-benar kembali membuka aplikasi setelah fase awal onboarding.
		q = q.Where("NOT EXISTS (SELECT 1 FROM ac_lifecycle_events e WHERE e.le_outlet = ac_outlet.ot_id AND e.le_event_name = ? AND e.le_occurred_at > DATE_ADD(ac_outlet.ot_created, INTERVAL 12 HOUR))", "app_opened")
	case ruleOnboardingH2:
		q = q.Where("NOT EXISTS (SELECT 1 FROM ac_layanan l WHERE l.ly_outlet = ac_outlet.ot_id)")
	case ruleOnboardingH3:
		q = q.Where("NOT EXISTS (SELECT 1 FROM ac_transaksi t WHERE t.tr_outlet = ac_outlet.ot_id)")
	}
	os, err := s.outlets(q)
	if err != nil {
		return nil, err
	}
	return wrap(r, os), nil
}
func (s *NotifAutomationService) inactiveCandidates(r model.LifecycleAutomationRule) ([]lifecycleCandidate, error) {
	type row struct {
		OutletID string `gorm:"column:outlet_id"`
	}
	var rows []row
	err := s.db.Model(&model.Transaksi{}).Select("tr_outlet AS outlet_id").Group("tr_outlet").Having("MAX(tr_created) BETWEEN ? AND ?", time.Now().Add(-30*24*time.Hour), time.Now().Add(-time.Duration(r.DelayHours)*time.Hour)).Scan(&rows).Error
	if err != nil {
		return nil, err
	}
	if len(rows) == 0 {
		return nil, nil
	}
	ids := make([]string, 0, len(rows))
	for _, x := range rows {
		ids = append(ids, x.OutletID)
	}
	os, err := s.outlets(s.db.Where("ot_id IN ?", ids))
	if err != nil {
		return nil, err
	}
	return wrap(r, os), nil
}
func (s *NotifAutomationService) dispatch(c lifecycleCandidate) {
	if s.quiet(c.outlet, c.rule) || s.recent(c.outlet.ID, c.rule.Key, c.rule.CooldownHours) || s.capped(c.outlet.ID) {
		return
	}
	p := map[string]interface{}{"target": c.rule.Target, "cta_label": c.rule.CTALabel, "notification_type": strings.ToLower(c.rule.Key)}
	for key, value := range c.payload {
		p[key] = value
	}
	if c.entityID != "" {
		p["entity_id"] = c.entityID
		p["topup_id"] = c.entityID
	}
	title, message := c.rule.Title, c.rule.Message
	if c.title != "" {
		title = c.title
	}
	if c.message != "" {
		message = c.message
	}
	err := notifier.CreateOutletNotification(s.db, c.outlet.ID, "LIFECYCLE", title, message, p)
	status, reason := "sent", ""
	if err != nil {
		status, reason = "failed", err.Error()
	}
	run := model.LifecycleAutomationRun{RuleKey: c.rule.Key, OutletID: c.outlet.ID, SourceEventID: c.sourceEventID, Status: status, Reason: reason}
	if err = s.db.Create(&run).Error; err != nil {
		log.Printf("lifecycle run gagal: %v", err)
		return
	}
	if status == "sent" {
		s.queueLifecycleEmail(run.ID, c.outlet, c.rule.Key, title, message, c.rule.CTALabel)
	}
}

func (s *NotifAutomationService) queueLifecycleEmail(runID uint, outlet model.Outlet, ruleKey, title, message, ctaLabel string) {
	var owner model.User
	if err := s.db.Select("usr_id", "usr_nama", "usr_email", "usr_status").First(&owner, outlet.UserID).Error; err != nil || owner.Status != 1 || strings.TrimSpace(owner.Email) == "" {
		return
	}

	go func() {
		s.emailSem <- struct{}{}
		defer func() { <-s.emailSem }()
		defer utils.Recover("lifecycle_email")

		ctaURL := strings.TrimSpace(config.GetEnv("LIFECYCLE_EMAIL_CTA_URL", "https://piposmart.example"))
		result, sendErr := s.emailSvc.SendLifecycleEmail(owner.Email, owner.Nama, outlet.Nama, title, message, ctaLabel, ctaURL)
		status, provider := "sent", "resend"
		var providerID, logMessage *string
		now := time.Now()
		sentAt := &now
		if result != nil {
			provider = result.Provider
			if id := strings.TrimSpace(result.ID); id != "" {
				providerID = &id
			}
			if reason := strings.TrimSpace(result.Reason); reason != "" {
				logMessage = &reason
			}
		}
		if sendErr != nil {
			status, sentAt = "failed", nil
			reason := sendErr.Error()
			logMessage = &reason
		}
		outletID, userID := outlet.ID, owner.ID
		entry := model.EmailDispatchLog{
			Category: "lifecycle:" + ruleKey, Email: owner.Email, UserID: &userID, OutletID: &outletID,
			DispatchDate: fmt.Sprintf("run-%d", runID), Status: status, Subject: fmt.Sprintf("%s | Piposmart Pro", title),
			Provider: provider, ProviderID: providerID, Message: logMessage, SentAt: sentAt,
		}
		if err := s.db.Create(&entry).Error; err != nil {
			log.Printf("lifecycle email log gagal untuk outlet %s: %v", outlet.ID, err)
		}
		if sendErr != nil {
			log.Printf("lifecycle email gagal untuk outlet %s rule %s: %v", outlet.ID, ruleKey, sendErr)
		}
	}()
}
func (s *NotifAutomationService) quiet(o model.Outlet, r model.LifecycleAutomationRule) bool {
	h := time.Now().In(o.GetLocation()).Hour()
	if r.QuietStartHour == r.QuietEndHour {
		return false
	}
	if r.QuietStartHour > r.QuietEndHour {
		return h >= r.QuietStartHour || h < r.QuietEndHour
	}
	return h >= r.QuietStartHour && h < r.QuietEndHour
}
func (s *NotifAutomationService) recent(outlet, key string, hours int) bool {
	if hours < 1 {
		hours = 1
	}
	var n int64
	s.db.Model(&model.LifecycleAutomationRun{}).Where("lar_outlet = ? AND lar_rule_key = ? AND lar_status = ? AND lar_created >= ?", outlet, key, "sent", time.Now().Add(-time.Duration(hours)*time.Hour)).Count(&n)
	return n > 0
}
func (s *NotifAutomationService) capped(outlet string) bool {
	var n int64
	s.db.Model(&model.LifecycleAutomationRun{}).Where("lar_outlet = ? AND lar_status = ? AND lar_created >= ?", outlet, "sent", time.Now().Add(-24*time.Hour)).Count(&n)
	return n > 0
}
func (s *NotifAutomationService) reconcileConversions() {
	var runs []model.LifecycleAutomationRun
	if s.db.Where("lar_status = ? AND lar_converted_at IS NULL AND lar_created >= ?", "sent", time.Now().AddDate(0, 0, -30)).Find(&runs).Error != nil {
		return
	}
	for _, r := range runs {
		var n int64
		switch r.RuleKey {
		case ruleExpiry:
			s.db.Model(&model.SubscriptionPurchase{}).Where("sp_outlet = ? AND sp_created >= ?", r.OutletID, r.CreatedAt).Count(&n)
		case ruleOnboardingH2:
			s.db.Model(&model.Layanan{}).Where("ly_outlet = ? AND ly_created >= ?", r.OutletID, r.CreatedAt).Count(&n)
		case ruleOnboardingH3, ruleInactive:
			s.db.Model(&model.Transaksi{}).Where("tr_outlet = ? AND tr_created >= ?", r.OutletID, r.CreatedAt).Count(&n)
		default:
			s.db.Model(&model.LifecycleEvent{}).Where("le_outlet = ? AND le_event_name = ? AND le_occurred_at >= ?", r.OutletID, "app_opened", r.CreatedAt).Count(&n)
		}
		if n > 0 {
			now := time.Now()
			s.db.Model(&r).Update("lar_converted_at", &now)
		}
	}
}

// runPayrollDueSweep mengingatkan owner tentang gaji yang belum dibayar dan
// jatuh tempo hari ini atau besok. Satu notifikasi per outlet per hari dan per
// jenis pengingat, jadi tidak berulang saat sweep berjalan lagi.
func (s *NotifAutomationService) runPayrollDueSweep() {
	defer utils.Recover("payroll_due_reminder")

	var outlets []model.Outlet
	if err := s.db.Where("ot_status = ?", 1).Find(&outlets).Error; err != nil {
		log.Printf("payroll due reminder gagal mengambil outlet: %v", err)
		return
	}
	for _, outlet := range outlets {
		if err := s.dispatchPayrollDue(outlet); err != nil {
			log.Printf("payroll due reminder outlet %s gagal: %v", outlet.ID, err)
		}
	}
}

func (s *NotifAutomationService) dispatchPayrollDue(outlet model.Outlet) error {
	now := time.Now().In(outlet.GetLocation())
	today := time.Date(now.Year(), now.Month(), now.Day(), 0, 0, 0, 0, now.Location())
	tomorrow := today.AddDate(0, 0, 1)

	var items []model.PayrollItem
	if err := s.db.Preload("Pegawai").
		Where("pi_outlet = ? AND pi_status = ? AND DATE(pi_due_date) BETWEEN ? AND ?",
			outlet.ID, "unpaid", today.Format("2006-01-02"), tomorrow.Format("2006-01-02")).
		Find(&items).Error; err != nil {
		return err
	}
	if len(items) == 0 {
		return nil
	}

	// Kelompokkan per "hari ini" dan "besok" supaya satu outlet cukup satu notifikasi per tahap.
	type group struct {
		label string
		names []string
		total int
	}
	groups := map[string]*group{}
	for _, item := range items {
		key, label := "besok", "besok"
		if item.DueDate.Format("2006-01-02") == today.Format("2006-01-02") {
			key, label = "hari_ini", "hari ini"
		}
		g := groups[key]
		if g == nil {
			g = &group{label: label}
			groups[key] = g
		}
		g.total++
		if item.Pegawai != nil && len(g.names) < 3 && strings.TrimSpace(item.Pegawai.Nama) != "" {
			g.names = append(g.names, item.Pegawai.Nama)
		}
	}

	for key, g := range groups {
		reminderKey := fmt.Sprintf("payroll_due|%s|%s|%s", outlet.ID, key, today.Format("2006-01-02"))
		var exists int64
		if err := s.db.Model(&model.NotifMaster{}).
			Where("nm_type = ? AND nm_payload LIKE ?", "payroll_due_reminder", "%"+reminderKey+"%").
			Count(&exists).Error; err != nil {
			return err
		}
		if exists > 0 {
			continue
		}

		title := fmt.Sprintf("Gaji jatuh tempo %s", g.label)
		message := fmt.Sprintf("%d pegawai belum dibayar gajinya", g.total)
		if len(g.names) > 0 {
			message = fmt.Sprintf("%s: %s", message, strings.Join(g.names, ", "))
			if g.total > len(g.names) {
				message = fmt.Sprintf("%s dan %d lainnya", message, g.total-len(g.names))
			}
		}
		message += ". Tandai sudah dibayar setelah transfer atau pembayaran tunai."

		payload := map[string]interface{}{
			"target":            "notification_detail",
			"cta_label":         "Lihat Gaji",
			"notification_type": "payroll_due_reminder",
			"reminder_key":      reminderKey,
		}
		if err := s.db.Transaction(func(tx *gorm.DB) error {
			return notifier.CreateOutletNotification(tx, outlet.ID, "PAYROLL", title, message, payload)
		}); err != nil {
			return err
		}
	}
	return nil
}
