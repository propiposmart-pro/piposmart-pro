# Piposmart Pro

Platform SaaS manajemen laundry multi-outlet: aplikasi kasir/owner (Flutter), backend API (Go) dan panel admin (Next.js) dalam satu repo.

| Folder | Isi | Detail |
|---|---|---|
| [`api/`](api/README.md) | Backend Go (Gin, GORM, MySQL, Redis) | REST API + WebSocket |
| [`app/`](app/README.md) | Aplikasi Flutter untuk owner & pegawai | Android, iOS, macOS |
| [`admin-web/`](admin-web/README.md) | Panel admin Next.js | Kelola tenant, membership, notifikasi |
| [`deploy/`](deploy/) | File Docker Compose untuk server dev & prod | dipakai oleh CI |
| [`.github/workflows/`](.github/workflows/) | CI/CD | deploy, bootstrap server, build Android |

## Model bisnis: membership per outlet

Setiap outlet berlangganan salah satu paket. Outlet baru mendapat trial dengan akses Pro.

| Paket | Inti |
|---|---|
| **Basic** | Transaksi tanpa batas, maks. 2 pegawai |
| **Business** | Maks. 10 pegawai, inventory, absensi, laporan lanjutan |
| **Pro** | Semua fitur Business + penggajian, laba/rugi, performa pegawai; pegawai tanpa batas |

- Pembelian lewat Play Store / App Store sebagai produk **sekali beli (non-renewing)**, durasi 1 atau 12 bulan.
- **RevenueCat** dipakai sebagai lapisan verifikasi: app membeli lewat SDK RevenueCat, lalu API memverifikasi transaksi ke RevenueCat sebelum menambah masa aktif outlet.
- Product ID (harus sama di Play Console, App Store Connect dan RevenueCat):
  Basic `_9m,_12m,_18m,_24m`, Business `_6m,_9m,_12m,_18m,_24m`, Pro `_1m,_6m,_9m,_12m,_18m,_24m` (15 produk, prefix `id.piposmart.pro.{basic,business,pro}`); bonus bulan 12/18/24 diatur di `pp_bonus_months`, bukan di store
- Batas paket ditegakkan di API: fitur terkunci (`402 ADDON_REQUIRED`), batas pegawai, dan transaksi ditolak saat membership expired.

## Lingkungan

| | Dev | Prod |
|---|---|---|
| API | https://api-dev.piposmart.com | https://api.piposmart.com |
| Admin | https://admin-dev.piposmart.com | https://admin.piposmart.com |
| Branch | `development` | `main` |
| Server | VPS dev (dipakai bersama project lain) | VPS khusus Piposmart *(belum disiapkan)* |

Health check API: `GET /health`. WebSocket: `wss://<api>/api/v1/ws`.

## Menjalankan secara lokal

Prasyarat: Go 1.25, Node 22+, Flutter 3.44, Docker, Android Studio / Xcode.

```bash
# 1. MySQL + Redis lokal
cd api && docker compose -f docker-compose.local.yml up -d

# 2. API  (salin api/.env.local.example -> api/.env lalu isi)
cd api && go run ./cmd/api

# 3. Admin web  (salin admin-web/.env.example -> admin-web/.env.local)
cd admin-web && npm install && npm run dev

# 4. App ke backend dev
cd app && ./scripts/run_dev.sh -d <device-id>
```

Detail tiap bagian ada di README masing-masing folder.

## CI/CD

| Workflow | Pemicu | Fungsi |
|---|---|---|
| `deploy-api-dev.yml` | push ke `development` (folder `api/`) | build image → GHCR → deploy ke VPS dev |
| `deploy-admin-dev.yml` | push ke `development` (folder `admin-web/`) | sama, untuk admin web |
| `deploy-api-prod.yml` / `deploy-admin-prod.yml` | push ke `main` | deploy prod; **otomatis dilewati** selama secret `PROD_SSH_HOST` belum ada |
| `bootstrap-prod.yml` | manual | pasang Docker, Traefik (HTTPS) dan MySQL di VPS prod baru |
| `build-android.yml` | manual | AAB release bertanda tangan upload key, siap upload ke Play Console |

Server tidak pernah build dari source: image dibangun di GitHub Actions lalu ditarik dari `ghcr.io/propiposmart-pro/*`.

### GitHub Secrets

Nilai secret **tidak pernah** ditulis di repo. Isi lewat `gh secret set NAMA -R propiposmart-pro/piposmart-pro`.

| Secret | Dipakai untuk |
|---|---|
| `SSH_HOST`, `SSH_KEY` | akses CI ke VPS dev |
| `DB_DSN`, `REDIS_PASSWORD`, `JWT_SECRET`, `IMPERSONATION_SECRET` | inti API dev |
| `GOOGLE_CLIENT_ID` | verifikasi Google Sign-In |
| `FIREBASE_SERVICE_ACCOUNT_JSON_BASE64` | push notification (FCM) |
| `FONNTE_TOKEN` | OTP & notifikasi WhatsApp |
| `RESEND_API_KEY`, `RESEND_FROM_EMAIL` | email |
| `REVENUECAT_SECRET_API_KEY` | verifikasi pembelian membership (key **V1**) |
| `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` | signing AAB release |
| `PROD_*` | versi production dari secret di atas, plus `PROD_SEED_ADMIN_EMAIL`, `PROD_SEED_ADMIN_PASSWORD`, `PROD_MYSQL_ROOT_PASSWORD`, `PROD_MYSQL_APP_PASSWORD` *(belum diisi)* |

Opsional: `GEMINI_API_KEY`, `OSS_ACCESS_KEY_ID`, `OSS_ACCESS_KEY_SECRET` (+ variable `OSS_BUCKET`, `OSS_PUBLIC_BASE_URL`, `STORAGE_DRIVER=oss`).

## Layanan pihak ketiga

| Layanan | Fungsi | Akun |
|---|---|---|
| Firebase (`piposmart-pro-ea032`) | push notification, Google Sign-In | propiposmart@gmail.com |
| RevenueCat (project *Piposmart Pro*) | verifikasi pembelian membership | — |
| Resend | email transaksional dari `piposmart.com` | — |
| Fonnte | OTP WhatsApp | *sementara*, ganti sebelum rilis |
| Cloudflare | DNS `piposmart.com` | — |
| Alibaba OSS | penyimpanan file prod | *belum* (dev memakai disk server) |

Daftar lengkap env, placeholder dan item sementara: [`ENV_MAPPING.md`](ENV_MAPPING.md).

## Sebelum rilis

- [ ] Ganti aset brand (ikon app, launch screen, logo, maskot)
- [ ] Google Maps API key milik Piposmart (sekarang sementara)
- [ ] Akun & nomor Fonnte khusus Piposmart
- [ ] Rotasi key Resend & RevenueCat
- [ ] Play Console: app, 15 produk rupiah, hubungkan ke RevenueCat (`goog_...`)
- [ ] VPS prod, secret `PROD_*`, jalankan `bootstrap-prod`
- [ ] Akun Apple Developer Piposmart, ganti Team ID iOS, produk App Store (`appl_...`)
