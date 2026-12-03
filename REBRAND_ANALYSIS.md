# Piposmart Pro — Rebrand dari AyoCuci

Dibuat 2026-11-30, diperbarui 2026-12-02.

Piposmart Pro adalah **hard fork** AyoCuci. Repo berdiri sendiri (`propiposmart-pro/piposmart-pro`), tanpa remote atau history AyoCuci. Bugfix AyoCuci tidak masuk otomatis dan harus di-port manual.

## Asal kode

| Folder | Sumber | Branch @ commit |
|---|---|---|
| `api/` | `ayocuci/AyoCuci_API` (Go, Gin, GORM, MySQL, Redis) | development @ e82a2f2 |
| `app/` | `ayocuci/AyoCuci_Apps` (Flutter, Provider) | development @ c7b78a1 |
| `admin-web/` | `ayocuci/ayocuci-admin-web` (Next.js 16, shadcn, SWR) | development @ 6511872 |

Yang disalin hanya file yang di-track git, tanpa history dan tanpa `.env`.

---

## Status per lapis

### Lapis 1 — Identitas teknis: ✅ selesai
Kata "ayocuci" sudah tidak ada di `api/`, `app/` maupun `admin-web/`.

| Item | Sekarang |
|---|---|
| Go module | `piposmart` |
| Pubspec name | `piposmart_pro` |
| Android applicationId / bundle id | `id.piposmart.pro.app` |
| Product ID store | `id.piposmart.pro.{basic,business,pro}_{1m,12m}` |
| Env var | `PIPOSMART_*` / `APP_NAME` |

### Lapis 2 — Infrastruktur & akun pihak ketiga: 🟡 hampir selesai
- ✅ Firebase: project baru `piposmart-pro-ea032`.
- ✅ Domain: `api(-dev).piposmart.com`, `admin(-dev).piposmart.com`.
- ✅ CI/CD: workflow baru aktif (deploy api/admin dev & prod, bootstrap prod, build Android).
- ✅ Dump data lama (`ayocuci_backup.sql`, `ayocuci.db`) sudah dihapus.
- ✅ Pembayaran membership: RevenueCat, non-renewing (lihat `README.md`).
- ⚠️ **Google Maps API key** di `AndroidManifest.xml` dan `AppDelegate.swift` masih milik project Google Cloud AyoCuci. Wajib diganti dengan key dari `piposmart-pro-ea032`, dibatasi ke `id.piposmart.pro.app`, **sebelum rilis**.
- ⏳ Kredensial lain (Nobu QRIS, Fonnte, Midtrans, Google Sign-In, storage, signing) harus baru. Daftarnya ada di `ENV_MAPPING.md`.
- ⏳ Server prod khusus Piposmart belum disiapkan.

### Lapis 3 — Branding visual & copy: 🟡 sebagian
- ✅ Logo dan ikon launcher Piposmart sudah dipakai.
- ⏳ Cek sisa copy lama di nota/struk, template WhatsApp, halaman Tentang Kami dan dokumen legal.

### Lapis 4 — Domain/flow produk: 🟡 sebagian
- ✅ Model bisnis sudah diganti: membership per outlet **Basic / Business / Pro**, menggantikan paket Hemat/Reguler/Sultan dan sistem koin. Batas paket ditegakkan di API.
- ⏳ Sisa kode koin masih ada di beberapa file `api/` dan `app/lib`. Perlu dicek apakah masih dipakai atau bisa dibuang.
- Istilah laundry (`layanan`, `parfum`, `nota`, status cucian) **dipertahankan**, karena Piposmart juga SaaS laundry.
- Nama tabel/kolom DB (`tr_catatan`, dll.) **sengaja tidak diubah**, supaya patch dari AyoCuci tetap mudah di-port.

---

## Keputusan yang sudah diambil
- Bisnis: SaaS manajemen laundry multi-outlet.
- Sinkronisasi: hard fork, bukan shared core.
- Domain: `piposmart.com`. Bundle id: `id.piposmart.pro.app`.
- Monetisasi: membership per outlet lewat IAP non-renewing + RevenueCat.

## Sisa pekerjaan
1. Ganti Google Maps API key (blocker rilis).
2. Isi kredensial pihak ketiga yang baru sesuai `ENV_MAPPING.md`.
3. Siapkan server prod Piposmart.
4. Bersihkan sisa kode koin dan copy lama di UI/nota/legal.
