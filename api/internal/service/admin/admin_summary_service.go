package admin

import (
	"piposmart/internal/database"
	"time"

	"gorm.io/gorm"
)

type AdminSummaryService struct {
	db *gorm.DB
}

func NewAdminSummaryService(db *gorm.DB) *AdminSummaryService {
	return &AdminSummaryService{db: db}
}

func (s *AdminSummaryService) GetPlatformOverview() (map[string]interface{}, error) {
	cacheKey := "admin:summary:platform:v4"
	var cached map[string]interface{}
	if database.GetCache(cacheKey, &cached) {
		return cached, nil
	}

	var res struct {
		TotalOutlets      int64 `gorm:"column:total_outlets"`
		ActiveOutlets     int64 `gorm:"column:active_outlets"`
		InactiveOutlets   int64 `gorm:"column:inactive_outlets"`
		TrialOutlets      int64 `gorm:"column:trial_outlets"`
		PaidOutlets       int64 `gorm:"column:paid_outlets"`
		ExpiredOutlets    int64 `gorm:"column:expired_outlets"`
		BasicOutlets      int64 `gorm:"column:basic_outlets"`
		BusinessOutlets   int64 `gorm:"column:business_outlets"`
		ProOutlets        int64 `gorm:"column:pro_outlets"`
		ExpiringOutlets7d int64 `gorm:"column:expiring_outlets_7d"`
		PurchasesToday    int64 `gorm:"column:purchases_today"`
		Purchases30d      int64 `gorm:"column:purchases_30d"`
		NewUsersToday     int64 `gorm:"column:new_users_today"`
		TransactionsToday int64 `gorm:"column:transactions_today"`
		// Status keaktifan nasabah (outlet) berbasis transaksi terakhir
		NasabahAktif7d        int64 `gorm:"column:nasabah_aktif_7d"`
		NasabahAktif30d       int64 `gorm:"column:nasabah_aktif_30d"`
		NasabahPasif          int64 `gorm:"column:nasabah_pasif"`
		NasabahDorman         int64 `gorm:"column:nasabah_dorman"`
		NasabahBelumTransaksi int64 `gorm:"column:nasabah_belum_transaksi"`
	}

	// "paid" = paket membership masih berlaku; "trial" = belum/tidak ada paket
	// aktif tetapi trial masih berjalan; selain itu expired.
	const paid = "(ot_plan IS NOT NULL AND ot_plan_expires_at > NOW())"
	const trial = "(NOT " + paid + " AND ot_trial_at > NOW())"
	query := `
		SELECT
			outlet.*,
			COALESCE(users.new_users_today, 0) as new_users_today,
			COALESCE(trx.transactions_today, 0) as transactions_today,
			COALESCE(purchases.purchases_today, 0) as purchases_today,
			COALESCE(purchases.purchases_30d, 0) as purchases_30d,
			COALESCE(keaktifan.nasabah_aktif_7d, 0) as nasabah_aktif_7d,
			COALESCE(keaktifan.nasabah_aktif_30d, 0) as nasabah_aktif_30d,
			COALESCE(keaktifan.nasabah_pasif, 0) as nasabah_pasif,
			COALESCE(keaktifan.nasabah_dorman, 0) as nasabah_dorman,
			COALESCE(keaktifan.nasabah_belum_transaksi, 0) as nasabah_belum_transaksi
		FROM (
			SELECT
				COUNT(*) as total_outlets,
				SUM(CASE WHEN ot_status = 1 AND (` + paid + ` OR ot_trial_at > NOW()) THEN 1 ELSE 0 END) as active_outlets,
				SUM(CASE WHEN ot_status = 1 AND (` + paid + ` OR ot_trial_at > NOW()) THEN 0 ELSE 1 END) as inactive_outlets,
				SUM(CASE WHEN ot_status = 1 AND ` + trial + ` THEN 1 ELSE 0 END) as trial_outlets,
				SUM(CASE WHEN ot_status = 1 AND ` + paid + ` THEN 1 ELSE 0 END) as paid_outlets,
				SUM(CASE WHEN NOT ` + paid + ` AND ot_trial_at <= NOW() THEN 1 ELSE 0 END) as expired_outlets,
				SUM(CASE WHEN ` + paid + ` AND ot_plan = 'BASIC' THEN 1 ELSE 0 END) as basic_outlets,
				SUM(CASE WHEN ` + paid + ` AND ot_plan = 'BUSINESS' THEN 1 ELSE 0 END) as business_outlets,
				SUM(CASE WHEN ` + paid + ` AND ot_plan = 'PRO' THEN 1 ELSE 0 END) as pro_outlets,
				SUM(CASE WHEN ` + paid + ` AND ot_plan_expires_at <= NOW() + INTERVAL 7 DAY THEN 1 ELSE 0 END) as expiring_outlets_7d
			FROM ac_outlet
		) outlet
		CROSS JOIN (
			SELECT COUNT(*) as new_users_today
			FROM ac_user
			WHERE usr_created >= CURDATE()
			  AND usr_created < DATE_ADD(CURDATE(), INTERVAL 1 DAY)
		) users
		CROSS JOIN (
			SELECT COUNT(*) as transactions_today
			FROM ac_transaksi
			WHERE tr_created >= CURDATE()
			  AND tr_created < DATE_ADD(CURDATE(), INTERVAL 1 DAY)
		) trx
		CROSS JOIN (
			SELECT
				SUM(CASE WHEN sp_created >= CURDATE() THEN 1 ELSE 0 END) as purchases_today,
				COUNT(*) as purchases_30d
			FROM pp_subscription_purchases
			WHERE sp_store <> 'ADMIN' AND sp_created >= NOW() - INTERVAL 30 DAY
		) purchases
		CROSS JOIN (
			SELECT
				SUM(CASE WHEN last_tx >= NOW() - INTERVAL 7 DAY THEN 1 ELSE 0 END) as nasabah_aktif_7d,
				SUM(CASE WHEN last_tx < NOW() - INTERVAL 7 DAY AND last_tx >= NOW() - INTERVAL 30 DAY THEN 1 ELSE 0 END) as nasabah_aktif_30d,
				SUM(CASE WHEN last_tx < NOW() - INTERVAL 30 DAY AND last_tx >= NOW() - INTERVAL 60 DAY THEN 1 ELSE 0 END) as nasabah_pasif,
				SUM(CASE WHEN last_tx < NOW() - INTERVAL 60 DAY THEN 1 ELSE 0 END) as nasabah_dorman,
				SUM(CASE WHEN last_tx IS NULL THEN 1 ELSE 0 END) as nasabah_belum_transaksi
			FROM (
				SELECT o.ot_id, tx.last_tx as last_tx
				FROM ac_outlet o
				LEFT JOIN (
					SELECT tr_outlet, MAX(tr_created) as last_tx
					FROM ac_transaksi GROUP BY tr_outlet
				) tx ON tx.tr_outlet = o.ot_id
			) outlet_last_tx
		) keaktifan`

	if err := s.db.Raw(query).Scan(&res).Error; err != nil {
		return nil, err
	}

	finalRes := map[string]interface{}{
		"total_outlets":       res.TotalOutlets,
		"active_tenant":       res.ActiveOutlets,
		"active_outlets":      res.ActiveOutlets,
		"inactive_outlets":    res.InactiveOutlets,
		"trial_outlets":       res.TrialOutlets,
		"paid_outlets":        res.PaidOutlets,
		"expired_outlets":     res.ExpiredOutlets,
		"basic_outlets":       res.BasicOutlets,
		"business_outlets":    res.BusinessOutlets,
		"pro_outlets":         res.ProOutlets,
		"expiring_outlets_7d": res.ExpiringOutlets7d,
		"purchases_today":     res.PurchasesToday,
		"purchases_30d":       res.Purchases30d,
		"new_users_today":     res.NewUsersToday,
		"transactions_today":  res.TransactionsToday,
		// Status keaktifan nasabah (outlet)
		"nasabah_aktif_7d":        res.NasabahAktif7d,
		"nasabah_aktif_30d":       res.NasabahAktif30d,
		"nasabah_pasif":           res.NasabahPasif,
		"nasabah_dorman":          res.NasabahDorman,
		"nasabah_belum_transaksi": res.NasabahBelumTransaksi,
	}

	database.SetCache(cacheKey, finalRes, 20*time.Second)
	return finalRes, nil
}

func (s *AdminSummaryService) GetGlobalActivity() ([]map[string]interface{}, error) {
	var logs []map[string]interface{}

	query := `
        SELECT 
            t.tr_id, 
            t.tr_total, 
            t.tr_status_order, 
            t.tr_created,
            o.ot_nama as outlet_name,
            p.pl_nama as customer_name
        FROM ac_transaksi t
        JOIN ac_outlet o ON t.tr_outlet = o.ot_id
        LEFT JOIN ac_pelanggan p ON t.tr_pelanggan = p.pl_id
        ORDER BY t.tr_created DESC
        LIMIT 20`

	err := s.db.Raw(query).Scan(&logs).Error
	return logs, err
}
