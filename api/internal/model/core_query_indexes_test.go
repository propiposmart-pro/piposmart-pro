package model

import (
	"reflect"
	"sync"
	"testing"

	"gorm.io/gorm/schema"
)

func TestCoreQueryCompositeIndexes(t *testing.T) {
	tests := []struct {
		model   any
		index   string
		columns []string
	}{
		{Transaksi{}, "idx_trx_outlet_created", []string{"tr_outlet", "tr_created"}},
		{Transaksi{}, "idx_trx_outlet_customer_created", []string{"tr_outlet", "tr_pelanggan", "tr_created"}},
		{DPTransaksi{}, "idx_dp_trx_date", []string{"dptr_transaksi", "dptr_tanggal_dp"}},
		{Pelanggan{}, "idx_customer_outlet_name", []string{"pl_outlet", "pl_nama"}},
		{Pelanggan{}, "idx_customer_outlet_phone", []string{"pl_outlet", "pl_nohp"}},
		{Parfum{}, "idx_perfume_outlet_name", []string{"pf_outlet", "pf_nama"}},
		{Item{}, "idx_item_outlet_name", []string{"it_outlet", "it_item"}},
		{MetodePembayaran{}, "idx_payment_method_outlet_status_name", []string{"mp_outlet", "mp_status", "mp_nama_metode"}},
		{Diskon{}, "idx_discount_outlet_status_created", []string{"dis_outlet", "dis_status", "dis_created"}},
		{KategoriPengeluaran{}, "idx_expense_category_outlet_status_name", []string{"kp_outlet", "kp_status", "kp_kategori"}},
		{Role{}, "idx_role_outlet_name", []string{"rl_outlet", "rl_nama"}},
		{Pegawai{}, "idx_employee_outlet_deleted", []string{"pg_outlet", "pg_deleted_at"}},
		{Outlet{}, "idx_outlet_owner_status_created", []string{"ot_user", "ot_status", "ot_created"}},
		{NotifReceiver{}, "idx_notif_outlet_id", []string{"nr_outlet", "nr_id"}},
		{NotifReceiver{}, "idx_notif_outlet_status", []string{"nr_outlet", "nr_status"}},
	}

	for _, tt := range tests {
		t.Run(tt.index, func(t *testing.T) {
			parsed, err := schema.Parse(tt.model, &sync.Map{}, schema.NamingStrategy{})
			if err != nil {
				t.Fatalf("parse schema: %v", err)
			}

			index := parsed.LookIndex(tt.index)
			if index == nil {
				t.Fatalf("index %q not found", tt.index)
			}

			columns := make([]string, 0, len(index.Fields))
			for _, field := range index.Fields {
				columns = append(columns, field.DBName)
			}
			if !reflect.DeepEqual(columns, tt.columns) {
				t.Fatalf("index %q columns = %v, want %v", tt.index, columns, tt.columns)
			}
		})
	}
}
