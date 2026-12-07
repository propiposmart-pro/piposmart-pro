package admin

import (
	"fmt"
	"piposmart/internal/database"
	"piposmart/internal/model"
	"piposmart/internal/model/admin"
	coreService "piposmart/internal/service"
	"piposmart/internal/utils"
	"time"

	"gorm.io/gorm"
)

type AdminUserService interface {
	GetAllOwners() ([]admin.OwnerListResult, error)
	GetOwnerDetail(id string) (map[string]interface{}, error)
	UpdateOwnerProfile(id string, updates map[string]interface{}) error
	DeleteOwner(id string, reason string, reasonDetail string) error
}

type adminUserService struct {
	db *gorm.DB
}

func NewAdminUserService(db *gorm.DB) AdminUserService {
	return &adminUserService{db}
}

func (s *adminUserService) GetAllOwners() ([]admin.OwnerListResult, error) {
	cacheKey := "admin:users:list:v1"
	var results []admin.OwnerListResult
	if database.GetCache(cacheKey, &results) {
		return results, nil
	}

	// Sesuaikan dengan kolom: usr_id, usr_nama, usr_email, usr_status, usr_created
	// Dan join ke ot_user di tabel ac_outlet
	query := `
		SELECT 
			u.usr_id as ac_id, 
			u.usr_nama as ac_nama, 
			u.usr_email as ac_email, 
			u.usr_nohp as ac_nohp,
			u.usr_status as ac_status, 
			u.usr_created as ac_created,
			COUNT(o.ot_id) as total_outlets
		FROM ac_user u
		LEFT JOIN ac_outlet o ON u.usr_id = o.ot_user
		GROUP BY u.usr_id, u.usr_nama, u.usr_email, u.usr_nohp, u.usr_status, u.usr_created
		ORDER BY u.usr_created DESC
	`

	err := s.db.Raw(query).Scan(&results).Error
	if err == nil {
		database.SetCache(cacheKey, results, 30*time.Second)
	}
	return results, err
}

func (s *adminUserService) GetOwnerDetail(id string) (map[string]interface{}, error) {
	var profile struct {
		ID         uint    `json:"id" gorm:"column:usr_id"`
		Name       string  `json:"name" gorm:"column:usr_nama"`
		Email      string  `json:"email" gorm:"column:usr_email"`
		NoHP       string  `json:"nohp" gorm:"column:usr_nohp"`
		Status     int     `json:"status" gorm:"column:usr_status"`
		LeadSource *string `json:"lead_source" gorm:"column:usr_lead_source"`
		CreatedAt  string  `json:"created_at" gorm:"column:usr_created"`
	}

	// 1. Basic Profile
	if err := s.db.Raw(`SELECT u.* FROM ac_user u WHERE u.usr_id = ?`, id).Scan(&profile).Error; err != nil {
		return nil, err
	}

	// 2. Ringkasan
	var stats struct {
		MembershipPurchases int `json:"membership_purchases"`
		TotalCustomers      int `json:"total_customers"`
	}
	s.db.Raw(`
		SELECT COUNT(*)
		FROM pp_subscription_purchases
		WHERE sp_owner = ? AND sp_store <> 'ADMIN'`, id).Scan(&stats.MembershipPurchases)
	s.db.Raw(`
		SELECT COUNT(DISTINCT pl_id)
		FROM ac_pelanggan
		WHERE pl_outlet IN (SELECT ot_id FROM ac_outlet WHERE ot_user = ?)`, id).Scan(&stats.TotalCustomers)

	// 3. Outlets Portfolio with Stats + membership
	outlets := []struct {
		ID            string     `json:"id" gorm:"column:ot_id"`
		Name          string     `json:"name" gorm:"column:ot_nama"`
		Status        int        `json:"status" gorm:"column:ot_status"`
		PlanCode      *string    `json:"plan_code" gorm:"column:ot_plan"`
		PlanExpiresAt *time.Time `json:"plan_expires_at" gorm:"column:ot_plan_expires_at"`
		TrialExpires  *time.Time `json:"trial_expires_at" gorm:"column:ot_trial_at"`
		TotalTrx      int        `json:"total_trx"`
		TotalRevenue  float64    `json:"total_revenue"`
	}{}
	s.db.Raw(`
		SELECT
			o.ot_id, o.ot_nama, o.ot_status, o.ot_plan, o.ot_plan_expires_at, o.ot_trial_at,
			COUNT(t.tr_id) as total_trx,
			COALESCE(SUM(t.tr_total), 0) as total_revenue
		FROM ac_outlet o
		LEFT JOIN ac_transaksi t ON o.ot_id = t.tr_outlet
		WHERE o.ot_user = ?
		GROUP BY o.ot_id, o.ot_nama, o.ot_status, o.ot_plan, o.ot_plan_expires_at, o.ot_trial_at`, id).Scan(&outlets)

	// 4. Riwayat membership semua outlet milik owner
	history := []map[string]interface{}{}
	s.db.Raw(`
		SELECT sp.sp_id, sp.sp_outlet, o.ot_nama AS outlet_nama, sp.sp_plan, sp.sp_duration_months,
			sp.sp_store, sp.sp_period_start, sp.sp_period_end, sp.sp_actor, sp.sp_created
		FROM pp_subscription_purchases sp
		JOIN ac_outlet o ON o.ot_id = sp.sp_outlet
		WHERE sp.sp_owner = ?
		ORDER BY sp.sp_created DESC
		LIMIT 30`, id).Scan(&history)

	return map[string]interface{}{
		"profile":            profile,
		"stats":              stats,
		"outlets":            outlets,
		"membership_history": history,
	}, nil
}

func (s *adminUserService) UpdateOwnerProfile(id string, updates map[string]interface{}) error {
	if email, ok := updates["usr_email"].(string); ok && email != "" {
		var count int64
		if err := s.db.Model(&model.User{}).
			Where("LOWER(usr_email) = LOWER(?) AND usr_id <> ?", email, id).
			Count(&count).Error; err != nil {
			return err
		}
		if count > 0 {
			return gorm.ErrDuplicatedKey
		}
	}

	if rawPassword, ok := updates["usr_password"].(string); ok && rawPassword != "" {
		hashed, err := utils.HashPassword(rawPassword)
		if err != nil {
			return err
		}
		updates["usr_password"] = hashed
	} else {
		delete(updates, "usr_password")
	}

	if len(updates) == 0 {
		return nil
	}

	if err := s.db.Model(&model.User{}).Where("usr_id = ?", id).Updates(updates).Error; err != nil {
		return err
	}
	database.InvalidateCache("admin:users:list:v1")
	return nil
}

func (s *adminUserService) DeleteOwner(id string, reason string, reasonDetail string) error {
	authSvc := coreService.NewAuthService(s.db)
	if err := authSvc.DeleteAccount(id, "user", reason, reasonDetail); err != nil {
		return err
	}
	database.InvalidateCache("admin:users:list:v1", fmt.Sprintf("admin:owner:detail:%s:v1", id))
	return nil
}
