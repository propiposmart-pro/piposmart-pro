// Package sysconfig membaca pengaturan sistem dari tabel ac_system_config,
// dengan nilai .env sebagai cadangan. Master Admin mengubahnya dari admin
// panel; perubahan berlaku tanpa redeploy (cache 30 detik).
package sysconfig

import (
	"strings"
	"sync"
	"time"

	"piposmart/internal/config"
	"piposmart/internal/model"

	"gorm.io/gorm"
)

// Definition menjelaskan satu pengaturan yang tampil di admin panel.
type Definition struct {
	Key         string `json:"key"`
	Label       string `json:"label"`
	Group       string `json:"group"`
	Help        string `json:"help"`
	Secret      bool   `json:"secret"`
	Placeholder string `json:"placeholder"`
}

// Definitions: daftar pengaturan yang boleh diubah dari admin panel.
var Definitions = []Definition{
	{Key: "SUPPORT_PHONE", Group: "Customer Support", Label: "Nomor telepon / WhatsApp CS", Help: "Format 62xxx. Kosongkan untuk menyembunyikan tombol telepon di aplikasi.", Placeholder: "6281234567890"},
	{Key: "SUPPORT_OPEN_DAYS", Group: "Customer Support", Label: "Hari layanan", Help: "Nomor hari dipisah koma: 1=Senin … 6=Sabtu, 7=Minggu.", Placeholder: "1,2,3,4,5,6"},
	{Key: "SUPPORT_OPEN_HOUR", Group: "Customer Support", Label: "Jam buka (WIB)", Help: "Jam 0–23.", Placeholder: "8"},
	{Key: "SUPPORT_CLOSE_HOUR", Group: "Customer Support", Label: "Jam tutup (WIB)", Help: "Jam 1–24, tidak termasuk jam ini.", Placeholder: "17"},
	{Key: "SUPPORT_IDLE_MINUTES", Group: "Customer Support", Label: "Sesi chat berakhir setelah diam (menit)", Help: "Sesi ditutup bila tidak ada pesan selama ini dan user tidak sedang menunggu CS.", Placeholder: "30"},
	{Key: "FONNTE_SUPPORT_GROUP_ID", Group: "WhatsApp (Fonnte)", Label: "ID grup WhatsApp CS", Help: "Grup yang menerima notifikasi chat CS baru.", Placeholder: "1203630xxxxxxxx@g.us"},
	{Key: "FONNTE_GROUP_ID", Group: "WhatsApp (Fonnte)", Label: "ID grup WhatsApp operasional", Help: "Grup notifikasi operasional yang sudah ada (hanya aktif di produksi)."},
	{Key: "FONNTE_TOKEN", Group: "WhatsApp (Fonnte)", Label: "Token Fonnte", Help: "Token utama untuk mengirim WhatsApp.", Secret: true},
	{Key: "FONNTE_TOKENS", Group: "WhatsApp (Fonnte)", Label: "Token Fonnte cadangan", Help: "Beberapa token dipisah koma, dipakai bergantian.", Secret: true},
	{Key: "ADMIN_WEB_URL", Group: "Umum", Label: "Alamat admin panel", Help: "Dipakai untuk tautan di notifikasi WhatsApp.", Placeholder: "https://admin.piposmart.com"},
}

var (
	mu       sync.RWMutex
	db       *gorm.DB
	cache    map[string]string
	loadedAt time.Time
)

const cacheTTL = 30 * time.Second

// Init dipanggil sekali saat server mulai.
func Init(database *gorm.DB) {
	mu.Lock()
	db = database
	cache = nil
	mu.Unlock()
}

func load() map[string]string {
	mu.RLock()
	if cache != nil && time.Since(loadedAt) < cacheTTL {
		c := cache
		mu.RUnlock()
		return c
	}
	d := db
	mu.RUnlock()
	values := map[string]string{}
	if d != nil {
		var rows []model.SystemConfig
		if err := d.Find(&rows).Error; err == nil {
			for _, row := range rows {
				values[row.Key] = row.Value
			}
		} else {
			mu.RLock()
			old := cache
			mu.RUnlock()
			if old != nil {
				return old
			}
		}
	}
	mu.Lock()
	cache, loadedAt = values, time.Now()
	mu.Unlock()
	return values
}

// Get mengembalikan nilai dari database bila diisi, selain itu dari .env.
func Get(key, fallback string) string {
	if v, ok := load()[key]; ok && strings.TrimSpace(v) != "" {
		return strings.TrimSpace(v)
	}
	return config.GetEnv(key, fallback)
}

// Source: "db" bila diisi dari admin panel, "env" bila dari .env, "" bila kosong.
func Source(key string) string {
	if v, ok := load()[key]; ok && strings.TrimSpace(v) != "" {
		return "db"
	}
	if config.GetEnv(key, "") != "" {
		return "env"
	}
	return ""
}

// Set menyimpan nilai; nilai kosong menghapus override sehingga kembali ke .env.
func Set(tx *gorm.DB, key, value, actor string) error {
	value = strings.TrimSpace(value)
	if value == "" {
		if err := tx.Delete(&model.SystemConfig{}, "sc_key = ?", key).Error; err != nil {
			return err
		}
	} else if err := tx.Save(&model.SystemConfig{Key: key, Value: value, UpdatedBy: actor}).Error; err != nil {
		return err
	}
	Invalidate()
	return nil
}

// Invalidate memaksa pembacaan ulang dari database.
func Invalidate() {
	mu.Lock()
	cache = nil
	mu.Unlock()
}

// Mask menampilkan 4 karakter terakhir dari nilai rahasia.
func Mask(value string) string {
	if value == "" {
		return ""
	}
	if len(value) <= 4 {
		return "••••"
	}
	return "••••••" + value[len(value)-4:]
}
