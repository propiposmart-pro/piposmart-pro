package service

import (
	"testing"

	"piposmart/internal/model"
)

func TestFinalizeKeuangan(t *testing.T) {
	k := RingkasanKeuangan{
		LunasLangsung: 50000, Pelunasan: 20000, DP: 10000, TopUpDeposit: 100000,
		PiutangBelumLunas: 30000, PiutangTagihan: 15000, PiutangDeposit: 25000,
		Pengeluaran: 40000, Pembatalan: 5000,
	}
	FinalizeKeuangan(&k)
	if k.PendapatanTransaksi != 80000 {
		t.Fatalf("pendapatan transaksi = %v", k.PendapatanTransaksi)
	}
	if k.PendapatanKotor != 180000 {
		t.Fatalf("pendapatan kotor = %v", k.PendapatanKotor)
	}
	if k.AkanDidapat != 45000 {
		t.Fatalf("akan didapat harus tanpa deposit, got %v", k.AkanDidapat)
	}
	if k.TotalPengeluaran != 45000 || k.PendapatanBersih != 135000 {
		t.Fatalf("pengeluaran %v bersih %v", k.TotalPengeluaran, k.PendapatanBersih)
	}
}

func TestFillChartDays(t *testing.T) {
	rows := []model.DailyChartData{{Date: "2026-12-02T00:00:00+07:00", Omset: 10}}
	out := FillChartDays(rows, "2026-11-30", "2026-12-02")
	if len(out) != 3 {
		t.Fatalf("want 3 days, got %d", len(out))
	}
	if out[0].Date != "2026-11-30" || out[0].Omset != 0 {
		t.Fatalf("gap day not zero-filled: %+v", out[0])
	}
	if out[2].Date != "2026-12-02" || out[2].Omset != 10 {
		t.Fatalf("data day lost: %+v", out[2])
	}
}
