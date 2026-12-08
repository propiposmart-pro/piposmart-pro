package admin

import (
	"fmt"
	"strings"
	"time"

	"gorm.io/gorm"
)

const analyticsDateLayout = "2006-01-02"
const analyticsMaxDays = 365

var analyticsDateSequenceSQL = buildAnalyticsDateSequenceSQL(analyticsMaxDays)

type AdminAnalyticsService struct {
	db *gorm.DB
}

type AnalyticsDateRange struct {
	Start time.Time
	End   time.Time
}

func NewAdminAnalyticsService(db *gorm.DB) *AdminAnalyticsService {
	return &AdminAnalyticsService{db: db}
}

func NewAnalyticsDateRange(start, end time.Time) AnalyticsDateRange {
	start = normalizeAnalyticsDate(start)
	end = normalizeAnalyticsDate(end)
	if end.Before(start) {
		start, end = end, start
	}
	return AnalyticsDateRange{Start: start, End: end}
}

func normalizeAnalyticsDate(value time.Time) time.Time {
	year, month, day := value.Date()
	return time.Date(year, month, day, 0, 0, 0, 0, value.Location())
}

func (r AnalyticsDateRange) Days() int {
	return int(r.End.Sub(r.Start).Hours()/24) + 1
}

func (r AnalyticsDateRange) StartSQL() string {
	return r.Start.Format(analyticsDateLayout)
}

func (r AnalyticsDateRange) EndSQL() string {
	return r.End.Format(analyticsDateLayout)
}

func buildAnalyticsDateSequenceSQL(maxDays int) string {
	parts := make([]string, maxDays)
	for i := 0; i < maxDays; i++ {
		parts[i] = fmt.Sprintf("SELECT %d AS seq", i)
	}
	return strings.Join(parts, " UNION ")
}

func analyticsDateSeriesSubquery() string {
	return fmt.Sprintf(`
		SELECT DATE(DATE_ADD(?, INTERVAL seq DAY)) AS date
		FROM (%s) n
		WHERE seq < ?`, analyticsDateSequenceSQL)
}

// ────────────────────────────────────────────────────────────
// 1. REVENUE STREAM
// ────────────────────────────────────────────────────────────

type RevenuePoint struct {
	Date     string `json:"date" gorm:"column:date"`
	Basic    int    `json:"basic" gorm:"column:basic"`
	Business int    `json:"business" gorm:"column:business"`
	Pro      int    `json:"pro" gorm:"column:pro"`
	Total    int    `json:"total" gorm:"column:total"`
}

// RevenueSummary kini menghitung pembelian membership dari store (bukan
// nominal rupiah: harga diatur di App Store / Play Store). Pemberian manual
// admin tidak dihitung.
type RevenueSummary struct {
	TotalPurchases    int            `json:"total_purchases"`
	BasicPurchases    int            `json:"basic_purchases"`
	BusinessPurchases int            `json:"business_purchases"`
	ProPurchases      int            `json:"pro_purchases"`
	AvgDailyPurchases float64        `json:"avg_daily_purchases"`
	Series            []RevenuePoint `json:"series"`

	// Retensi (all-time): outlet yang pernah membeli membership, dibagi
	// pembeli sekali vs perpanjang (>=2x).
	PaidOutlets       int     `json:"paid_outlets"`
	NewPaidOutlets    int     `json:"new_paid_outlets"`
	RepeatPaidOutlets int     `json:"repeat_paid_outlets"`
	RepeatRate        float64 `json:"repeat_rate"`
}

func (s *AdminAnalyticsService) GetRevenueStream(dateRange AnalyticsDateRange) (RevenueSummary, error) {
	var series []RevenuePoint

	query := fmt.Sprintf(`
		SELECT
			dates.date,
			COALESCE(p.basic, 0) AS basic,
			COALESCE(p.business, 0) AS business,
			COALESCE(p.pro, 0) AS pro,
			COALESCE(p.total, 0) AS total
		FROM (%s) dates
		LEFT JOIN (
			SELECT DATE(sp_created) AS d,
				SUM(CASE WHEN sp_plan = 'BASIC' THEN 1 ELSE 0 END) AS basic,
				SUM(CASE WHEN sp_plan = 'BUSINESS' THEN 1 ELSE 0 END) AS business,
				SUM(CASE WHEN sp_plan = 'PRO' THEN 1 ELSE 0 END) AS pro,
				COUNT(*) AS total
			FROM pp_subscription_purchases
			WHERE sp_store <> 'ADMIN'
			  AND DATE(sp_created) BETWEEN ? AND ?
			GROUP BY DATE(sp_created)
		) p ON p.d = dates.date
		ORDER BY dates.date ASC`, analyticsDateSeriesSubquery())

	err := s.db.Raw(
		query,
		dateRange.StartSQL(), dateRange.Days(),
		dateRange.StartSQL(), dateRange.EndSQL(),
	).Scan(&series).Error
	if err != nil {
		return RevenueSummary{}, err
	}

	var sum RevenueSummary
	for _, point := range series {
		sum.BasicPurchases += point.Basic
		sum.BusinessPurchases += point.Business
		sum.ProPurchases += point.Pro
		sum.TotalPurchases += point.Total
	}
	if dateRange.Days() > 0 {
		sum.AvgDailyPurchases = float64(sum.TotalPurchases) / float64(dateRange.Days())
	}

	var retensi struct {
		PaidOutlets int `gorm:"column:paid_outlets"`
		NewPaid     int `gorm:"column:new_paid"`
		RepeatPaid  int `gorm:"column:repeat_paid"`
	}
	s.db.Raw(`
		SELECT
			COUNT(*) AS paid_outlets,
			SUM(CASE WHEN c = 1 THEN 1 ELSE 0 END) AS new_paid,
			SUM(CASE WHEN c >= 2 THEN 1 ELSE 0 END) AS repeat_paid
		FROM (
			SELECT sp_outlet, COUNT(*) AS c
			FROM pp_subscription_purchases
			WHERE sp_store <> 'ADMIN'
			GROUP BY sp_outlet
		) x`).Scan(&retensi)

	sum.Series = series
	sum.PaidOutlets = retensi.PaidOutlets
	sum.NewPaidOutlets = retensi.NewPaid
	sum.RepeatPaidOutlets = retensi.RepeatPaid
	if retensi.PaidOutlets > 0 {
		sum.RepeatRate = float64(retensi.RepeatPaid) / float64(retensi.PaidOutlets)
	}
	return sum, nil
}

// ────────────────────────────────────────────────────────────
// 2. GROWTH METRICS
// ────────────────────────────────────────────────────────────

type GrowthPoint struct {
	Date           string `json:"date" gorm:"column:date"`
	NewOwners      int    `json:"new_owners" gorm:"column:new_owners"`
	NewOutlets     int    `json:"new_outlets" gorm:"column:new_outlets"`
}

type GrowthSummary struct {
	TotalNewOwners      int           `json:"total_new_owners"`
	TotalNewOutlets     int           `json:"total_new_outlets"`
	RecentNewOwners     int           `json:"recent_new_owners"`
	TrialOutlets        int           `json:"trial_outlets"`
	ProOutlets          int           `json:"pro_outlets"`
	ExpiredOutlets      int           `json:"expired_outlets"`
	ConversionRate      float64       `json:"conversion_rate"`
	Series              []GrowthPoint `json:"series"`
}

func (s *AdminAnalyticsService) GetGrowthMetrics(dateRange AnalyticsDateRange) (GrowthSummary, error) {
	var series []GrowthPoint

	query := fmt.Sprintf(`
		SELECT
			dates.date,
			COALESCE(u.new_owners, 0) AS new_owners,
			COALESCE(o.new_outlets, 0) AS new_outlets
		FROM (%s) dates
		LEFT JOIN (
			SELECT
				DATE(usr_created) AS d,
				COUNT(*) AS new_owners
			FROM ac_user
			WHERE DATE(usr_created) BETWEEN ? AND ?
			GROUP BY DATE(usr_created)
		) u ON u.d = dates.date
		LEFT JOIN (
			SELECT DATE(ot_created) AS d, COUNT(*) AS new_outlets
			FROM ac_outlet
			WHERE DATE(ot_created) BETWEEN ? AND ?
			GROUP BY DATE(ot_created)
		) o ON o.d = dates.date
		ORDER BY dates.date ASC`, analyticsDateSeriesSubquery())

	err := s.db.Raw(
		query,
		dateRange.StartSQL(), dateRange.Days(),
		dateRange.StartSQL(), dateRange.EndSQL(),
		dateRange.StartSQL(), dateRange.EndSQL(),
	).Scan(&series).Error
	if err != nil {
		return GrowthSummary{}, err
	}

	var totalOwners, totalOutlets int
	for _, point := range series {
		totalOwners += point.NewOwners
		totalOutlets += point.NewOutlets
	}

	var trialCount, proCount, expiredCount int64
	s.db.Raw(`SELECT
		COALESCE(SUM(CASE WHEN ot_plan IS NOT NULL AND ot_plan_expires_at > NOW() THEN 1 ELSE 0 END), 0) as pro,
		COALESCE(SUM(CASE WHEN NOT (ot_plan IS NOT NULL AND ot_plan_expires_at > NOW()) AND ot_trial_at > NOW() THEN 1 ELSE 0 END), 0) as trial,
		COALESCE(SUM(CASE WHEN NOT (ot_plan IS NOT NULL AND ot_plan_expires_at > NOW()) AND ot_trial_at <= NOW() THEN 1 ELSE 0 END), 0) as expired
		FROM ac_outlet`).Row().Scan(&proCount, &trialCount, &expiredCount)

	totalSubscriptionOutlets := proCount + trialCount + expiredCount
	conversionRate := 0.0
	if totalSubscriptionOutlets > 0 {
		conversionRate = float64(proCount) / float64(totalSubscriptionOutlets) * 100
	}

	var recentNewOwners int64
	s.db.Raw(`
		SELECT COUNT(*)
		FROM ac_user
		WHERE DATE(usr_created) BETWEEN GREATEST(?, DATE_SUB(?, INTERVAL 2 DAY)) AND ?`,
		dateRange.StartSQL(), dateRange.EndSQL(), dateRange.EndSQL(),
	).Scan(&recentNewOwners)

	return GrowthSummary{
		TotalNewOwners:      totalOwners,
		TotalNewOutlets:     totalOutlets,
		RecentNewOwners:     int(recentNewOwners),
		TrialOutlets:        int(trialCount),
		ProOutlets:          int(proCount),
		ExpiredOutlets:      int(expiredCount),
		ConversionRate:      conversionRate,
		Series:              series,
	}, nil
}

// ────────────────────────────────────────────────────────────
// 3. GEOGRAPHIC BREAKDOWN
// ────────────────────────────────────────────────────────────

type GeoPoint struct {
	Name       string  `json:"name" gorm:"column:name"`
	Count      int     `json:"count" gorm:"column:count"`
	Percentage float64 `json:"percentage" gorm:"column:percentage"`
}

type GeoSummary struct {
	TopProvinsi  []GeoPoint `json:"top_provinsi"`
	TopKota      []GeoPoint `json:"top_kota"`
	TotalOutlets int        `json:"total_outlets"`
}

var provinsiNames = map[string]string{
	"11": "Aceh", "12": "Sumatera Utara", "13": "Sumatera Barat",
	"14": "Riau", "15": "Jambi", "16": "Sumatera Selatan",
	"17": "Bengkulu", "18": "Lampung", "19": "Kep. Bangka Belitung",
	"21": "Kep. Riau", "31": "DKI Jakarta", "32": "Jawa Barat",
	"33": "Jawa Tengah", "34": "DI Yogyakarta", "35": "Jawa Timur",
	"36": "Banten", "51": "Bali", "52": "Nusa Tenggara Barat",
	"53": "Nusa Tenggara Timur", "61": "Kalimantan Barat", "62": "Kalimantan Tengah",
	"63": "Kalimantan Selatan", "64": "Kalimantan Timur", "65": "Kalimantan Utara",
	"71": "Sulawesi Utara", "72": "Sulawesi Tengah", "73": "Sulawesi Selatan",
	"74": "Sulawesi Tenggara", "75": "Gorontalo", "76": "Sulawesi Barat",
	"81": "Maluku", "82": "Maluku Utara", "91": "Papua Barat", "94": "Papua",
}

func resolveProvinsiName(code string) string {
	if name, ok := provinsiNames[code]; ok {
		return name
	}
	if len(code) >= 2 {
		if name, ok := provinsiNames[code[:2]]; ok {
			return name
		}
	}
	if code == "" || code == "Tidak Diketahui" {
		return "Tidak Diketahui"
	}
	return code
}

func (s *AdminAnalyticsService) GetGeographicBreakdown(dateRange AnalyticsDateRange) (GeoSummary, error) {
	var topProvinsiRaw []GeoPoint
	var topKota []GeoPoint
	var totalOutlets int64

	s.db.Raw(`SELECT COUNT(*) FROM ac_outlet WHERE DATE(ot_created) BETWEEN ? AND ?`, dateRange.StartSQL(), dateRange.EndSQL()).Scan(&totalOutlets)
	if totalOutlets == 0 {
		return GeoSummary{
			TopProvinsi:  []GeoPoint{},
			TopKota:      []GeoPoint{},
			TotalOutlets: 0,
		}, nil
	}

	s.db.Raw(`
		SELECT
			COALESCE(ot_provinsi, '') AS name,
			COUNT(*) AS count,
			ROUND(COUNT(*) * 100.0 / ?, 1) AS percentage
		FROM ac_outlet
		WHERE DATE(ot_created) BETWEEN ? AND ?
		GROUP BY ot_provinsi
		ORDER BY count DESC
		LIMIT 15`, totalOutlets, dateRange.StartSQL(), dateRange.EndSQL()).Scan(&topProvinsiRaw)

	topProvinsi := make([]GeoPoint, 0, len(topProvinsiRaw))
	for _, point := range topProvinsiRaw {
		topProvinsi = append(topProvinsi, GeoPoint{
			Name:       resolveProvinsiName(point.Name),
			Count:      point.Count,
			Percentage: point.Percentage,
		})
	}

	s.db.Raw(`
		SELECT
			COALESCE(ot_kota, 'Tidak Diketahui') AS name,
			COUNT(*) AS count,
			ROUND(COUNT(*) * 100.0 / ?, 1) AS percentage
		FROM ac_outlet
		WHERE DATE(ot_created) BETWEEN ? AND ?
		GROUP BY ot_kota
		ORDER BY count DESC
		LIMIT 10`, totalOutlets, dateRange.StartSQL(), dateRange.EndSQL()).Scan(&topKota)

	return GeoSummary{
		TopProvinsi:  topProvinsi,
		TopKota:      topKota,
		TotalOutlets: int(totalOutlets),
	}, nil
}

// ────────────────────────────────────────────────────────────
// 4. PLATFORM ACTIVITY
// ────────────────────────────────────────────────────────────

type ActivityPoint struct {
	Date          string  `json:"date" gorm:"column:date"`
	ActiveOutlets int     `json:"active_outlets" gorm:"column:active_outlets"`
	TotalOrders   int     `json:"total_orders" gorm:"column:total_orders"`
	GMV           float64 `json:"gmv" gorm:"column:gmv"`
}

type ActivitySummary struct {
	TodayActiveOutlets int             `json:"today_active_outlets"`
	TodayOrders        int             `json:"today_orders"`
	TodayGMV           float64         `json:"today_gmv"`
	TotalWorkforce     int             `json:"total_workforce"`
	TotalCustomers     int             `json:"total_customers"`
	AvgOrdersPerOutlet float64         `json:"avg_orders_per_outlet"`
	Series             []ActivityPoint `json:"series"`
}

func (s *AdminAnalyticsService) GetPlatformActivity(dateRange AnalyticsDateRange) (ActivitySummary, error) {
	var series []ActivityPoint

	query := fmt.Sprintf(`
		SELECT
			dates.date,
			COALESCE(act.active_outlets, 0) AS active_outlets,
			COALESCE(act.total_orders, 0) AS total_orders,
			COALESCE(act.gmv, 0) AS gmv
		FROM (%s) dates
		LEFT JOIN (
			SELECT
				DATE(tr_created) AS d,
				COUNT(DISTINCT tr_outlet) AS active_outlets,
				COUNT(*) AS total_orders,
				SUM(tr_total) AS gmv
			FROM ac_transaksi
			WHERE DATE(tr_created) BETWEEN ? AND ?
			GROUP BY DATE(tr_created)
		) act ON act.d = dates.date
		ORDER BY dates.date ASC`, analyticsDateSeriesSubquery())

	err := s.db.Raw(
		query,
		dateRange.StartSQL(), dateRange.Days(),
		dateRange.StartSQL(), dateRange.EndSQL(),
	).Scan(&series).Error
	if err != nil {
		return ActivitySummary{}, err
	}

	var periodActiveOutlets int64
	var periodOrders int64
	var periodGMV float64
	s.db.Raw(`SELECT COUNT(DISTINCT tr_outlet) FROM ac_transaksi WHERE DATE(tr_created) = ?`, dateRange.EndSQL()).Scan(&periodActiveOutlets)
	s.db.Raw(`SELECT COUNT(*) FROM ac_transaksi WHERE DATE(tr_created) = ?`, dateRange.EndSQL()).Scan(&periodOrders)
	s.db.Raw(`SELECT COALESCE(SUM(tr_total), 0) FROM ac_transaksi WHERE DATE(tr_created) = ?`, dateRange.EndSQL()).Scan(&periodGMV)

	var totalWorkforce int64
	var totalCustomers int64
	s.db.Raw(`SELECT COUNT(*) FROM ac_pegawai WHERE pg_status = 1`).Scan(&totalWorkforce)
	s.db.Raw(`SELECT COUNT(DISTINCT pl_id) FROM ac_pelanggan`).Scan(&totalCustomers)

	avgOrders := 0.0
	if periodActiveOutlets > 0 {
		avgOrders = float64(periodOrders) / float64(periodActiveOutlets)
	}

	return ActivitySummary{
		TodayActiveOutlets: int(periodActiveOutlets),
		TodayOrders:        int(periodOrders),
		TodayGMV:           periodGMV,
		TotalWorkforce:     int(totalWorkforce),
		TotalCustomers:     int(totalCustomers),
		AvgOrdersPerOutlet: avgOrders,
		Series:             series,
	}, nil
}

// ────────────────────────────────────────────────────────────
// 6. INACTIVE OWNERS
// ────────────────────────────────────────────────────────────

type InactiveOwner struct {
	ID                  string  `json:"id" gorm:"column:id"`
	Name                string  `json:"name" gorm:"column:name"`
	Email               string  `json:"email" gorm:"column:email"`
	TotalOutlets        int     `json:"total_outlets" gorm:"column:total_outlets"`
	LastTransactionDate *string `json:"last_transaction_date" gorm:"column:last_transaction_date"`
}

type InactiveOwnerSummary struct {
	Days   int             `json:"days"`
	Total  int             `json:"total"`
	Owners []InactiveOwner `json:"owners"`
}

func (s *AdminAnalyticsService) GetInactiveOwners(dateRange AnalyticsDateRange) (InactiveOwnerSummary, error) {
	var owners []InactiveOwner

	query := `
		SELECT
			u.usr_id as id,
			u.usr_nama as name,
			u.usr_email as email,
			COUNT(DISTINCT o.ot_id) as total_outlets,
			MAX(t.tr_created) as last_transaction_date
		FROM ac_user u
		LEFT JOIN ac_outlet o ON o.ot_user = u.usr_id
		LEFT JOIN ac_transaksi t ON t.tr_outlet = o.ot_id AND DATE(t.tr_created) <= ?
		GROUP BY u.usr_id, u.usr_nama, u.usr_email
		HAVING (MAX(t.tr_created) IS NULL OR DATE(MAX(t.tr_created)) < ?)
		ORDER BY last_transaction_date ASC
		LIMIT 100`

	err := s.db.Raw(query, dateRange.EndSQL(), dateRange.StartSQL()).Scan(&owners).Error
	if err != nil {
		return InactiveOwnerSummary{}, err
	}

	return InactiveOwnerSummary{
		Days:   dateRange.Days(),
		Total:  len(owners),
		Owners: owners,
	}, nil
}
