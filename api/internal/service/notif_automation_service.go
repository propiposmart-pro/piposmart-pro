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
	ruleExpiry               = "LANGGANAN_EXPIRE"
	ruleOnboardingH1         = "LIFECYCLE_ONBOARDING_H1"
	ruleOnboardingH2         = "LIFECYCLE_ONBOARDING_H2"
	ruleOnboardingH3         = "LIFECYCLE_ONBOARDING_H3"
	ruleInactive             = "LIFECYCLE_INACTIVE"
	ruleAddonRecommendLegacy = "LIFECYCLE_ADDON_RECOMMENDATION"
	ruleAddonDebt            = "LIFECYCLE_ADDON_REPORT_DEBT"
	ruleAddonProfitLoss      = "LIFECYCLE_ADDON_REPORT_PROFIT_LOSS"
	ruleAddonDeposit         = "LIFECYCLE_ADDON_REPORT_DEPOSIT"
	ruleAddonPayroll         = "LIFECYCLE_ADDON_PAYROLL"
	ruleAddonAttendance      = "LIFECYCLE_ADDON_ATTENDANCE"
	ruleAddonPerformance     = "LIFECYCLE_ADDON_EMPLOYEE_PERFORMANCE"
	ruleAddonServiceSummary  = "LIFECYCLE_ADDON_SERVICE_SUMMARY"
	ruleAddonCustomerGrowth  = "LIFECYCLE_ADDON_CUSTOMER_GROWTH"
	ruleBirthday             = "CUSTOMER_BIRTHDAY"
	addonFamilyCooldownHours = 48
)

var defaultLifecycleRules = []model.LifecycleAutomationRule{
	{Key: ruleExpiry, Name: "Membership hampir habis", Description: "Ingatkan owner saat trial atau paket membership outlet mendekati akhir.", IsActive: true, CooldownHours: 48, ThresholdValue: 7, Priority: 100, Title: "Masa aktif outlet segera berakhir", Message: "Masa aktif outletmu segera berakhir. Perpanjang membership agar transaksi dan fitur outlet tetap berjalan.", CTALabel: "Perpanjang", Target: "membership", QuietStartHour: 20, QuietEndHour: 9},
	{Key: ruleOnboardingH1, Name: "Onboarding H+1", Description: "Ajak owner baru kembali membuka dan mencoba aplikasi.", IsActive: true, DelayHours: 24, CooldownHours: 720, Priority: 60, Title: "Yuk, mulai gunakan Piposmart Pro", Message: "Outletmu sudah siap. Buka Piposmart Pro dan kenali fitur yang membantu operasional harianmu.", CTALabel: "Buka Piposmart Pro", Target: "home", QuietStartHour: 20, QuietEndHour: 9},
	// Deprecated: onboarding H+2 tidak lagi dikirim, tetapi rule dipertahankan
	// agar histori pengiriman dan metric lama tetap dapat dibaca.
	{Key: ruleOnboardingH2, Name: "Onboarding H+2", Description: "Ajak owner membuat layanan pertama.", IsActive: false, DelayHours: 48, CooldownHours: 720, Priority: 55, Title: "Siapkan layanan pertamamu", Message: "Tambahkan layanan dan harga agar outletmu siap menerima transaksi.", CTALabel: "Buat Layanan", Target: "service-list", QuietStartHour: 20, QuietEndHour: 9},
	{Key: ruleOnboardingH3, Name: "Onboarding H+3", Description: "Ajak owner mencatat transaksi pertama.", IsActive: true, DelayHours: 72, CooldownHours: 720, Priority: 50, Title: "Catat transaksi pertamamu", Message: "Layananmu sudah siap. Coba buat transaksi pertama untuk mulai memakai Piposmart Pro.", CTALabel: "Mulai Transaksi", Target: "home", QuietStartHour: 20, QuietEndHour: 9},
	{Key: ruleInactive, Name: "Reaktivasi outlet", Description: "Ajak kembali outlet yang tidak bertransaksi beberapa hari.", IsActive: true, DelayHours: 72, CooldownHours: 168, Priority: 40, Title: "Sudah beberapa hari tidak bertemu", Message: "Yuk kembali ke Piposmart Pro dan lanjutkan kelola outletmu dengan lebih praktis.", CTALabel: "Kembali ke Piposmart Pro", Target: "home", QuietStartHour: 20, QuietEndHour: 9},
	{Key: ruleAddonDebt, Name: "Upgrade: Laporan Piutang", Description: "Tawarkan laporan piutang ketika outlet memiliki minimal 3 pembayaran belum lunas.", IsActive: true, CooldownHours: 720, Priority: 48, Title: "Pantau piutang lebih mudah", Message: "Masih ada pembayaran pelanggan yang belum selesai. Pantau seluruh tagihan dalam satu layar dengan Laporan Piutang.", CTALabel: "Lihat Paket", Target: "membership", QuietStartHour: 20, QuietEndHour: 9},
	{Key: ruleAddonProfitLoss, Name: "Upgrade: Laporan Laba Rugi", Description: "Tawarkan laporan laba rugi setelah minimal 10 transaksi dan 3 pengeluaran dalam 30 hari.", IsActive: true, CooldownHours: 720, Priority: 47, Title: "Lihat hasil usaha lebih jelas", Message: "Bandingkan pemasukan dan pengeluaran untuk mengetahui laba atau rugi outletmu.", CTALabel: "Lihat Paket", Target: "membership", QuietStartHour: 20, QuietEndHour: 9},
	{Key: ruleAddonDeposit, Name: "Upgrade: Laporan Deposit", Description: "Tawarkan laporan deposit setelah minimal 3 aktivitas deposit dalam 30 hari.", IsActive: true, CooldownHours: 720, Priority: 46, Title: "Deposit pelanggan mulai aktif", Message: "Pantau saldo, top up, dan pemakaian deposit pelanggan dengan lebih mudah.", CTALabel: "Lihat Paket", Target: "membership", QuietStartHour: 20, QuietEndHour: 9},
	{Key: ruleAddonPayroll, Name: "Upgrade: Payroll Karyawan", Description: "Tawarkan payroll ketika absensi aktif dan minimal 2 pegawai memiliki catatan kehadiran.", IsActive: true, CooldownHours: 720, Priority: 45, Title: "Saatnya rapikan pembayaran gaji", Message: "Kelola komponen dan catatan pembayaran gaji berdasarkan aktivitas pegawai.", CTALabel: "Lihat Paket", Target: "membership", QuietStartHour: 20, QuietEndHour: 9},
	{Key: ruleAddonAttendance, Name: "Upgrade: Absensi Karyawan", Description: "Tawarkan absensi ketika outlet memiliki minimal 2 pegawai aktif.", IsActive: true, CooldownHours: 720, Priority: 44, Title: "Kelola kehadiran pegawai lebih rapi", Message: "Catat absensi dan riwayat kerja pegawai langsung dari Piposmart Pro.", CTALabel: "Lihat Paket", Target: "membership", QuietStartHour: 20, QuietEndHour: 9},
	{Key: ruleAddonPerformance, Name: "Upgrade: Karyawan Performance", Description: "Tawarkan performa karyawan ketika ada minimal 3 pegawai dan 20 transaksi dalam 30 hari.", IsActive: true, CooldownHours: 720, Priority: 43, Title: "Pantau performa setiap pegawai", Message: "Lihat aktivitas dan produktivitas pegawai dengan lebih mudah.", CTALabel: "Lihat Paket", Target: "membership", QuietStartHour: 20, QuietEndHour: 9},
	{Key: ruleAddonServiceSummary, Name: "Upgrade: Ringkasan Per Layanan", Description: "Tawarkan ringkasan layanan ketika ada minimal 3 layanan dan 20 transaksi dalam 30 hari.", IsActive: true, CooldownHours: 720, Priority: 42, Title: "Layanan mana yang paling sering dipilih?", Message: "Lihat performa transaksi untuk setiap layanan dalam satu ringkasan.", CTALabel: "Lihat Paket", Target: "membership", QuietStartHour: 20, QuietEndHour: 9},
	{Key: ruleAddonCustomerGrowth, Name: "Upgrade: Pertumbuhan Pelanggan", Description: "Tawarkan analisa pelanggan ketika ada minimal 20 pelanggan aktif dan 5 pelanggan berulang.", IsActive: true, CooldownHours: 720, Priority: 41, Title: "Kenali pelanggan yang kembali", Message: "Pantau pelanggan baru, pelanggan berulang, dan pertumbuhan pelanggan outletmu.", CTALabel: "Lihat Paket", Target: "membership", QuietStartHour: 20, QuietEndHour: 9},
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
		return tx.Model(&model.LifecycleAutomationRule{}).
			Where("laru_key = ?", ruleAddonRecommendLegacy).
			Update("laru_is_active", false).Error
	})
}
func (s *NotifAutomationService) runSweep() {
	defer utils.Recover("notif_automation")

	s.runBirthdaySweep()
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
	for _, outlet := range outlets {
		now := time.Now().In(outlet.GetLocation())
		if now.Hour() < 8 || now.Hour() >= 18 {
			continue
		}
		var customers []model.Pelanggan
		if err := s.db.Where("pl_outlet = ? AND pl_tanggal_lahir IS NOT NULL AND MONTH(pl_tanggal_lahir) = ? AND DAY(pl_tanggal_lahir) = ?", outlet.ID, int(now.Month()), now.Day()).Find(&customers).Error; err != nil {
			log.Printf("birthday scheduler outlet %s gagal: %v", outlet.ID, err)
			continue
		}
		for _, customer := range customers {
			sourceID := fmt.Sprintf("%s:%d", customer.ID, now.Year())
			var count int64
			s.db.Model(&model.LifecycleAutomationRun{}).
				Where("lar_rule_key = ? AND lar_outlet = ? AND lar_source_event_id = ? AND lar_status = ?", ruleBirthday, outlet.ID, sourceID, "sent").Count(&count)
			if count > 0 {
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
	case ruleAddonDebt, ruleAddonProfitLoss, ruleAddonDeposit,
		ruleAddonPayroll, ruleAddonAttendance, ruleAddonPerformance,
		ruleAddonServiceSummary, ruleAddonCustomerGrowth:
		return s.addonRecommendationCandidates(r)
	}
	return nil, nil
}

type addonRecommendation struct {
	link     string
	eligible func(string) bool
}

// addonRecommendationCandidates menjalankan satu worker yang hanya mengenal
// satu add-on. Koordinasi antar-worker dilakukan terpusat saat dispatch.
func (s *NotifAutomationService) addonRecommendationCandidates(r model.LifecycleAutomationRule) ([]lifecycleCandidate, error) {
	var outlets []model.Outlet
	if err := s.db.Where("ot_status = ?", 1).Find(&outlets).Error; err != nil {
		return nil, err
	}
	subs := NewSubscriptionService(s.db)

	count := func(modelValue interface{}, where string, args ...interface{}) int64 {
		var n int64
		s.db.Model(modelValue).Where(where, args...).Count(&n)
		return n
	}
	activeEmployees := func(outletID string) int64 {
		return count(&model.Pegawai{}, "pg_outlet = ? AND pg_status = ? AND pg_deleted_at IS NULL", outletID, 1)
	}
	transactions30d := func(outletID string) int64 {
		return count(&model.Transaksi{}, "tr_outlet = ? AND tr_created >= ?", outletID, time.Now().Add(-30*24*time.Hour))
	}

	recommendations := map[string]addonRecommendation{
		ruleAddonDebt: {link: "REPORT_DEBT", eligible: func(id string) bool {
			return count(&model.Transaksi{}, "tr_outlet = ? AND tr_status_pembayaran <> ?", id, "Lunas") >= 3
		}},
		ruleAddonProfitLoss: {link: "REPORT_PROFIT_LOSS", eligible: func(id string) bool {
			since := time.Now().Add(-30 * 24 * time.Hour)
			return count(&model.Transaksi{}, "tr_outlet = ? AND tr_created >= ?", id, since) >= 10 && count(&model.Pengeluaran{}, "pg_outlet = ? AND pg_tanggal >= ?", id, since) >= 3
		}},
		ruleAddonDeposit: {link: "REPORT_DEPOSIT", eligible: func(id string) bool {
			return count(&model.CustomerDepositLedger{}, "cdl_outlet = ? AND cdl_created >= ?", id, time.Now().Add(-30*24*time.Hour)) >= 3
		}},
		ruleAddonPayroll: {link: "PAYROLL", eligible: func(id string) bool {
			if ok, _ := subs.CheckFeatureAccess(id, "ATTENDANCE"); !ok {
				return false
			}
			var distinct int64
			s.db.Model(&model.AttendanceRecord{}).Where("atr_outlet = ? AND atr_work_date >= ?", id, time.Now().Add(-30*24*time.Hour)).Distinct("atr_employee").Count(&distinct)
			return distinct >= 2
		}},
		ruleAddonAttendance: {link: "ATTENDANCE", eligible: func(id string) bool {
			return activeEmployees(id) >= 2
		}},
		ruleAddonPerformance: {link: "KARYAWAN_PERFORMANCE", eligible: func(id string) bool {
			return activeEmployees(id) >= 3 && transactions30d(id) >= 20
		}},
		ruleAddonServiceSummary: {link: "REPORT_SERVICE_SUMMARY", eligible: func(id string) bool {
			return count(&model.Layanan{}, "ly_outlet = ?", id) >= 3 && transactions30d(id) >= 20
		}},
		ruleAddonCustomerGrowth: {link: "REPORT_CUSTOMER_GROWTH", eligible: func(id string) bool {
			if count(&model.Pelanggan{}, "pl_outlet = ? AND pl_status = ?", id, 1) < 20 {
				return false
			}
			var repeatCustomers int64
			repeatCustomerQuery := s.db.Table("ac_transaksi").
				Select("tr_pelanggan").
				Where("tr_outlet = ? AND tr_created >= ? AND tr_pelanggan <> ''", id, time.Now().Add(-60*24*time.Hour)).
				Group("tr_pelanggan").
				Having("COUNT(*) > 1")
			s.db.Table("(?) AS repeat_customers", repeatCustomerQuery).Count(&repeatCustomers)
			return repeatCustomers >= 5
		}},
	}

	recommendation, exists := recommendations[r.Key]
	if !exists {
		return nil, nil
	}
	result := make([]lifecycleCandidate, 0)
	for _, outlet := range outlets {
		// Rekomendasikan upgrade hanya untuk outlet berlangganan aktif yang
		// paketnya belum membuka fitur ini.
		acc, err := subs.AccessFor(outlet.ID)
		if err != nil || acc.Status != model.SubscriptionStatusActive || acc.HasFeature(recommendation.link) {
			continue
		}
		if !recommendation.eligible(outlet.ID) {
			continue
		}
		result = append(result, lifecycleCandidate{
			rule: r, outlet: outlet, sourceEventID: recommendation.link,
			message: r.Message + " Tersedia di paket yang lebih tinggi.",
			payload: map[string]interface{}{"feature_link": recommendation.link, "current_plan": acc.PlanCode},
		})
	}
	return result, nil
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
	os, err := s.outlets(s.db.Where("ot_created BETWEEN ? AND ?", start, end))
	if err != nil {
		return nil, err
	}
	out := []lifecycleCandidate{}
	for _, o := range os {
		var n int64
		switch r.Key {
		case ruleOnboardingH1:
			// Abaikan sesi registrasi pertama; H+1 dianggap berhasil bila owner
			// benar-benar kembali membuka aplikasi setelah fase awal onboarding.
			s.db.Model(&model.LifecycleEvent{}).Where("le_outlet = ? AND le_event_name = ? AND le_occurred_at > ?", o.ID, "app_opened", o.CreatedAt.Add(12*time.Hour)).Count(&n)
		case ruleOnboardingH2:
			s.db.Model(&model.Layanan{}).Where("ly_outlet = ?", o.ID).Count(&n)
		case ruleOnboardingH3:
			s.db.Model(&model.Transaksi{}).Where("tr_outlet = ?", o.ID).Count(&n)
		}
		if n == 0 {
			out = append(out, lifecycleCandidate{rule: r, outlet: o})
		}
	}
	return out, nil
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
	out := []lifecycleCandidate{}
	for _, x := range rows {
		var o model.Outlet
		if s.db.Where("ot_id = ? AND ot_status = ?", x.OutletID, 1).First(&o).Error == nil {
			out = append(out, lifecycleCandidate{rule: r, outlet: o})
		}
	}
	return out, nil
}

func (s *NotifAutomationService) dispatch(c lifecycleCandidate) {
	if s.quiet(c.outlet, c.rule) || s.recent(c.outlet.ID, c.rule.Key, c.rule.CooldownHours) || s.addonFamilyCapped(c) || s.capped(c.outlet.ID) {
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
func isAddonRecommendationRule(key string) bool {
	return strings.HasPrefix(key, "LIFECYCLE_ADDON_")
}
func (s *NotifAutomationService) addonFamilyCapped(c lifecycleCandidate) bool {
	if !isAddonRecommendationRule(c.rule.Key) {
		return false
	}
	var n int64
	s.db.Model(&model.LifecycleAutomationRun{}).Where(
		"lar_outlet = ? AND lar_rule_key LIKE ? AND lar_status = ? AND lar_created >= ?",
		c.outlet.ID,
		"LIFECYCLE_ADDON_%",
		"sent",
		time.Now().Add(-addonFamilyCooldownHours*time.Hour),
	).Count(&n)
	return n > 0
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
		case ruleAddonRecommendLegacy, ruleAddonDebt,
			ruleAddonProfitLoss, ruleAddonDeposit, ruleAddonPayroll,
			ruleAddonAttendance, ruleAddonPerformance,
			ruleAddonServiceSummary, ruleAddonCustomerGrowth:
			s.db.Model(&model.SubscriptionPurchase{}).Where("sp_outlet = ? AND sp_created >= ?", r.OutletID, r.CreatedAt).Count(&n)
		default:
			s.db.Model(&model.LifecycleEvent{}).Where("le_outlet = ? AND le_event_name = ? AND le_occurred_at >= ?", r.OutletID, "app_opened", r.CreatedAt).Count(&n)
		}
		if n > 0 {
			now := time.Now()
			s.db.Model(&r).Update("lar_converted_at", &now)
		}
	}
}
