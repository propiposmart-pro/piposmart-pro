package service

import (
	"errors"
	"fmt"
	"piposmart/internal/model"
	"piposmart/internal/utils"
	"strconv"
	"strings"
	"time"

	"gorm.io/gorm"
)

type RegisterService struct {
	db         *gorm.DB
	roleSvc    *RoleService
	parfumSvc  *ParfumService
	layananSvc *LayananService
	katExpSvc  *KategoriPengeluaranService
	paySvc     *MetodePembayaranService
	itemSvc    *ItemService
	emailSvc   *EmailService
}

func NewRegisterService(
	db *gorm.DB,
	r *RoleService,
	p *ParfumService,
	l *LayananService,
	k *KategoriPengeluaranService,
	pay *MetodePembayaranService,
	i *ItemService,
) *RegisterService {
	return &RegisterService{
		db:         db,
		roleSvc:    r,
		parfumSvc:  p,
		layananSvc: l,
		katExpSvc:  k,
		paySvc:     pay,
		itemSvc:    i,
		emailSvc:   NewEmailService(),
	}
}

type RegisterResult struct {
	User   model.User
	Outlet model.Outlet
}

func (s *RegisterService) FinalRegister(userData model.User, outletData model.Outlet) (*RegisterResult, error) {
	result := &RegisterResult{}

	err := s.db.Transaction(func(tx *gorm.DB) error {
		now := time.Now()
		// 2. SIMPAN USER (OWNER)
		if err := tx.Create(&userData).Error; err != nil {
			return fmt.Errorf("gagal simpan user: %v", err)
		}

		// 4. SETUP OUTLET (Trial & Limitasi Dasar)
		outletData.UserID = userData.ID
		outletData.ID = utils.GenOutletID(tx, userData.ID)
		outletData.IsMetodePembayaran = 1
		outletData.IsFiturDiskon = 1
		outletData.TrialExpiresAt = now.AddDate(0, 0, model.TrialDays+1)
		outletData.MaxPegawaiBase = 2
		outletData.ActivatedAt = nil

		if err := tx.Create(&outletData).Error; err != nil {
			return fmt.Errorf("gagal simpan outlet: %v", err)
		}

		ownerIDStr := strconv.FormatUint(uint64(userData.ID), 10)

		// 6. NOTIFIKASI SELAMAT DATANG USER BARU
		welcomeNotifID := utils.GenNotifID()
		welcomeTitle := utils.CleanNotificationText("Akun Piposmart Pro Siap Digunakan", "Notifikasi Piposmart Pro")
		welcomeMessage := utils.CleanNotificationText(
			fmt.Sprintf("Akun laundry kamu sudah aktif dengan trial %d hari (akses Pro). Mulai atur layanan, pelanggan, dan transaksi dari satu aplikasi.", model.TrialDays),
			"Akun laundry kamu sudah aktif. Mulai kelola operasional laundry dari Piposmart Pro.",
		)
		tx.Exec(`INSERT INTO ac_notif_master (nm_id, nm_kategori, nm_judul, nm_pesan, nm_userupdate, nm_created) 
			VALUES (?, 'SISTEM', ?, ?, 'SYSTEM', NOW())`,
			welcomeNotifID,
			welcomeTitle,
			welcomeMessage,
		)
		tx.Exec(`INSERT INTO ac_notif_receiver (nr_nm_id, nr_outlet, nr_status) VALUES (?, ?, 0)`, welcomeNotifID, outletData.ID)

		// 7. SEEDER DATA DEFAULT
		if err := s.roleSvc.CreateDefaultRoles(tx, outletData.ID, ownerIDStr); err != nil {
			return fmt.Errorf("gagal membuat role default: %v", err)
		}
		if err := s.parfumSvc.CreateDefaultParfums(tx, outletData.ID, ownerIDStr); err != nil {
			return fmt.Errorf("gagal membuat parfum default: %v", err)
		}
		if err := s.layananSvc.CreateDefaultLayanans(tx, outletData.ID, ownerIDStr); err != nil {
			return fmt.Errorf("gagal membuat layanan default: %v", err)
		}
		if err := s.katExpSvc.CreateDefaultCategories(tx, outletData.ID, ownerIDStr); err != nil {
			return fmt.Errorf("gagal membuat kategori pengeluaran default: %v", err)
		}
		if err := s.paySvc.CreateDefaultMethods(tx, outletData.ID, ownerIDStr); err != nil {
			return fmt.Errorf("gagal membuat metode pembayaran default: %v", err)
		}
		if err := CreateDefaultRaks(tx, outletData.ID, ownerIDStr); err != nil {
			return fmt.Errorf("gagal membuat rak default: %v", err)
		}
		if err := s.itemSvc.CreateDefaultItems(tx, outletData.ID, ownerIDStr); err != nil {
			return fmt.Errorf("gagal membuat item default: %v", err)
		}

		result.User = userData
		result.Outlet = outletData

		return nil
	})

	if err != nil {
		return nil, err
	}

	return result, nil
}

func (s *RegisterService) SendWelcomeEmail(result *RegisterResult) error {
	if result == nil {
		return nil
	}

	email := strings.TrimSpace(result.User.Email)
	if email == "" {
		return nil
	}

	var existing model.EmailDispatchLog
	err := s.db.
		Where("edl_category = ? AND edl_user_id = ? AND edl_status = ?", "welcome_account", result.User.ID, "sent").
		Order("edl_id DESC").
		First(&existing).Error
	if err == nil {
		return nil
	}
	if err != nil && !errors.Is(err, gorm.ErrRecordNotFound) {
		return err
	}

	sendResult, sendErr := s.emailSvc.SendWelcomeEmail(
		email,
		result.User.Nama,
		result.Outlet.Nama,
		model.TrialDays,
	)

	logStatus := "sent"
	provider := "resend"
	var providerID *string
	var message *string
	now := time.Now()
	sentAt := &now

	if sendResult != nil {
		provider = sendResult.Provider
		if id := strings.TrimSpace(sendResult.ID); id != "" {
			providerID = &id
		}
		if reason := strings.TrimSpace(sendResult.Reason); reason != "" {
			message = &reason
		}
	}

	if sendErr != nil {
		logStatus = "failed"
		sentAt = nil
		msg := sendErr.Error()
		message = &msg
	}

	outletID := result.Outlet.ID
	entry := model.EmailDispatchLog{
		Category:     "welcome_account",
		Email:        email,
		UserID:       &result.User.ID,
		OutletID:     &outletID,
		DispatchDate: time.Now().Format("2006-01-02"),
		Status:       logStatus,
		Subject:      "Selamat Datang di Piposmart Pro",
		Provider:     provider,
		ProviderID:   providerID,
		Message:      message,
		SentAt:       sentAt,
	}
	if createErr := s.db.Create(&entry).Error; createErr != nil {
		return createErr
	}

	return sendErr
}

func candidatePhoneDigits(phone string) []string {
	normalized := NormalizePhoneForOTP(phone)
	candidates := []string{normalized}

	if strings.HasPrefix(normalized, "62") && len(normalized) > 2 {
		local := "0" + normalized[2:]
		bare := normalized[2:]
		candidates = append(candidates, local, bare)
	}

	seen := make(map[string]struct{}, len(candidates))
	deduped := make([]string, 0, len(candidates))
	for _, candidate := range candidates {
		candidate = strings.TrimSpace(candidate)
		if candidate == "" {
			continue
		}
		if _, exists := seen[candidate]; exists {
			continue
		}
		seen[candidate] = struct{}{}
		deduped = append(deduped, candidate)
	}

	return deduped
}

func (s *RegisterService) IsPhoneRegistered(phone string) bool {
	var count int64
	candidates := candidatePhoneDigits(phone)
	if len(candidates) == 0 {
		return false
	}

	s.db.Model(&model.User{}).
		Where("REGEXP_REPLACE(COALESCE(usr_nohp, ''), '[^0-9]', '') IN ?", candidates).
		Count(&count)
	return count > 0
}

func (s *RegisterService) IsEmailRegistered(email string) bool {
	var count int64
	s.db.Model(&model.User{}).Where("LOWER(usr_email) = LOWER(?)", email).Count(&count)
	return count > 0
}
