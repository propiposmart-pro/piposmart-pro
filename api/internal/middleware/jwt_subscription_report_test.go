package middleware

import "testing"

func TestIsSubscriptionLockedReport(t *testing.T) {
	cases := []struct {
		method, path string
		want         bool
	}{
		{"GET", "/api/v1/finance/report-income/methods", true},
		{"GET", "/api/v1/finance/report-profit-loss/detail-expense", false},
		{"GET", "/api/v1/finance/omset-growth", true},
		{"GET", "/api/v1/report/services", true},
		{"GET", "/api/v1/report-customer/top", true},
		{"GET", "/api/v1/finance/report-omset", false},
		{"GET", "/api/v1/finance/report-expense", false},
		{"GET", "/api/v1/report-customer/growth", false},
		{"POST", "/api/v1/report/services", false},
	}
	for _, c := range cases {
		if got := isSubscriptionLockedReport(c.method, c.path); got != c.want {
			t.Errorf("%s %s: got %v want %v", c.method, c.path, got, c.want)
		}
	}
}
