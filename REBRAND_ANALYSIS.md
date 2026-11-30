# Piposmart Pro — Analisa Rebrand Total dari AyoCuci

Dibuat: 2026-11-30. Sumber disalin (file yang di-track git saja, tanpa history & tanpa `.env`) dari:

| Folder baru | Sumber | Branch @ commit |
|---|---|---|
| `api/` | `Workspace/ayocuci/AyoCuci_API` (Go, Gin, GORM, MySQL, Redis) | development @ e82a2f2 |
| `app/` | `Workspace/ayocuci/AyoCuci_Apps` (Flutter, Provider) | development @ c7b78a1 |
| `admin-web/` | `Workspace/ayocuci/ayocuci-admin-web` (Next.js 16, shadcn, SWR) | development @ 6511872 |

Yang sudah dibereskan saat setup:
- Binary ikut ter-commit di repo lama dibuang: `api/{api_server,main,app,tmp_build}` (~45 MB masing-masing), `app/23.aab` (68 MB).
- Semua GitHub Actions dimatikan (`*.yml.disabled`), karena workflow-nya deploy ke server AyoCuci.
- Belum ada `git init`.

---

## Kedalaman rebrand: 4 lapis

Total jejak: kata "ayocuci" muncul di **~657 file / ~2.850 baris**, istilah domain laundry di **~3.550 baris**.

| App | File berisi brand | Baris brand | Baris istilah laundry |
|---|---|---|---|
| api | 213 | 714 | 965 |
| app | 420 | 2.099 | 2.538 |
| admin-web | 24 | 38 | 53 |

### Lapis 1 — Identitas teknis (wajib, mekanis, risiko rendah)
Bisa dikerjakan pakai find/replace + build check.

| Item | Sekarang | Usulan |
|---|---|---|
| Go module | `module ayocuci` (192 file import `"ayocuci/...`) | `piposmart` |
| Pubspec name | `ayocucinew` (366 file `package:ayocucinew/`) | `piposmart_pro` |
| Android namespace | `id.ayocuci.app` | `id.piposmart.pro` |
| Android applicationId | `id.co.ayocuci.apps` (+ `.dev`) | `id.piposmart.pro.app` (+ `.dev`) |
| iOS bundle id | `id.ayocuci.app` | sama dengan Android / ditentukan |
| App name | `Ayo Cuci` / `AyoCuci Dev` | `Piposmart Pro` / `Piposmart Pro Dev` |
| IAP product id | `com.ayocuci.coin.*` (21), `com.ayocuci.outlet.*` (8) | `id.piposmart.pro.*` — harus didaftar ulang di App Store/Play |
| FCM channel | `ayocuci_brand_alerts_v2` | `piposmart_alerts_v1` |
| DB | `ayocuci_db`, `ayocuci_dev_db`, user `ayocuci_ai_ro` | `piposmart_db`, dst. |
| Env var | `AYOCUCI_API_HOST` | `PIPOSMART_API_HOST` |
| Package npm | `ayocuci_admin_web` | `piposmart_admin_web` |

### Lapis 2 — Infrastruktur & akun pihak ketiga (wajib, butuh akun baru — bukan kerja kode)
⚠️ Ini yang paling berbahaya kalau terlewat: app baru bisa nembak data/akun AyoCuci produksi.

- **Firebase**: `google-services.json`, `GoogleService-Info.plist` (iOS & macOS), `firebase_options.dart` masih milik project Firebase AyoCuci → buat project Firebase baru, `flutterfire configure`.
- **Domain/API**: `api.ayocuci.id`, `api-dev.ayocuci.id`, `ayocuci.co.id`, `ayocuci.id` hardcode di app & admin → pindah ke config per-flavor (`dart_defines`) dan domain Piposmart.
- **Storage**: bucket OSS `ayocuci-data.oss-ap-southeast-3...` → bucket baru.
- **Payment**: Midtrans (34 file), Nobu QRIS SNAP (41 file, butuh kredensial merchant + key RSA baru), IAP (132 file, produk baru di store).
- **WhatsApp OTP**: Fonnte (11 file) → device/token baru.
- **Google Sign-In**: client ID baru (Android SHA-1, iOS, web).
- **Server & CI**: server prod AyoCuci `187.127.109.86`, secrets GitHub → server & secrets baru, lalu nyalakan lagi workflow.
- **Signing**: keystore Android & sertifikat iOS baru (tidak ikut tersalin — memang jangan).
- **Data**: `api/ayocuci_backup.sql`, `api/ayocuci.db` ikut ter-copy → kemungkinan berisi data pelanggan nyata; sebaiknya dihapus dan diganti seed bersih.

### Lapis 3 — Branding visual & copy (wajib, butuh aset desain)
- Logo/ikon: `app/assets/icons/logo/*`, `ic_logo*.webp`, `Logo Ayocuci fix parah.webp`, launcher icon Android/iOS, splash, favicon & logo admin-web.
- Tema: warna, font (sekarang Inter) di theme Flutter & Tailwind admin-web.
- Teks: "AyoCuci" di string UI, nota/struk, template WhatsApp/email, notifikasi push, halaman Tentang Kami (`screens/settings/tentangKami`), dokumen legal (`legal_document`).

### Lapis 4 — Domain/flow produk (tergantung bisnis Piposmart Pro — paling besar)
Arsitektur (multi-tenant, owner/outlet/pegawai, RBAC, koin & langganan, absensi, payroll, laporan, inventory, voucher, admin panel) **generik dan bisa dipakai utuh**.

Yang spesifik laundry dan perlu diputuskan (pertahankan / ganti nama / buang):
- **Model API**: `layanan`, `parfum`, `jenis_produk`, `item`, `addon_transaksi`, `dp_transaksi`, `status` (status cucian), `nota`, `transaksi` / `detail_transaksi`.
- **Paket langganan**: Hemat / Reguler / Sultan + ekonomi koin.
- **Screen Flutter terdampak terbanyak**: `shared/widgets`, `operational/transaction/order`, `operational/transaction/widgets`, `inventory`, `settings/koin`, `providers`, `ringkasan`, `status`.
- **Admin-web**: wording "laundry/owner laundry", ekonomi koin, paket.
- **Migrasi khusus AyoCuci** (edobi, Binatu, lead-ops) — kemungkinan dibuang.

Catatan: nama tabel/kolom DB (`tr_catatan`, dll.) sebaiknya **tidak** diubah kalau tidak perlu; cukup ganti di layer UI/label, supaya patch dari AyoCuci tetap gampang di-port.

---

## Strategi yang disarankan

1. **Putuskan model sinkronisasi** dengan AyoCuci:
   - *Hard fork* (sekarang): bebas ubah apa saja, tapi bugfix AyoCuci harus di-port manual.
   - *Shared core*: kalau mau terus ikut update AyoCuci, idealnya brand & domain dijadikan config/flavor (white-label) — lebih mahal di awal.
2. Kerjakan berurutan: Lapis 2 (isolasi infra) → Lapis 1 (rename mekanis + `go build` / `flutter analyze` / `next build`) → Lapis 3 → Lapis 4.
3. `git init` + repo baru setelah Lapis 1, supaya diff rename terpisah dari perubahan fitur.

## Yang perlu diputuskan pemilik produk
- Piposmart Pro itu untuk bisnis apa, dan apa flow transaksi utamanya?
- Nama package/bundle id & domain final.
- Pertahankan sistem koin & paket langganan, atau ganti?
- Payment mana yang dipakai (Midtrans, Nobu QRIS, IAP)?
- Hard fork atau shared core dengan AyoCuci?
