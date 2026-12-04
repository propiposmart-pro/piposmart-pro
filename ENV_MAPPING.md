# Piposmart Pro — Mapping Environment & Akun

Dibuat: 2026-11-30. Dasar: `.env.example`, kode `os.Getenv`, dan secrets/vars GitHub Actions dari AyoCuci.
Status: **hard fork, repo baru, nol hubungan ke AyoCuci** → semua nilai di bawah harus BARU, jangan salin nilai AyoCuci.

Template siap isi: `api/.env.example`, `app/dart_defines/{dev,prod}.json`, `admin-web/.env.example`.

---

## 1. API (`api/`)

### Wajib (server tidak jalan tanpa ini)
| Env | Isi | Sumber / cara dapat |
|---|---|---|
| `APP_PORT` | `8080` | bebas |
| `ENV` | `development` / `production` | bebas |
| `DB_DSN` | `user:pass@tcp(host:3306)/piposmart_db?parseTime=true&charset=utf8mb4&loc=Local` | MySQL baru |
| `JWT_SECRET` | string acak ≥ 64 char | `openssl rand -hex 48` |
| `IMPERSONATION_SECRET` | string acak (login-as dari admin panel) | `openssl rand -hex 32` |
| `REDIS_ADDR` `REDIS_USERNAME` `REDIS_PASSWORD` `REDIS_DB` | cache & notif | Redis baru |

### Storage file (foto, bukti, nota)
| Env | Isi |
|---|---|
| `STORAGE_DRIVER` / `UPLOAD_STORAGE` | `local` (dev) atau `oss` (prod) |
| `OSS_ENDPOINT` `OSS_BUCKET` `OSS_ACCESS_KEY_ID` `OSS_ACCESS_KEY_SECRET` | Alibaba Cloud OSS — bucket baru mis. `piposmart-data` |
| `OSS_PREFIX` `OSS_OBJECT_ACL` `OSS_PUBLIC_BASE_URL` | prefix, `public-read`, URL publik bucket/CDN |

### Login & notifikasi
| Env | Fungsi | Sumber |
|---|---|---|
| `GOOGLE_CLIENT_ID` | verifikasi Google Sign-In | Google Cloud Console (OAuth client Web) |
| `FIREBASE_SERVICE_ACCOUNT_JSON_BASE64` | kirim push FCM | Firebase project baru → Service account → `base64 -i file.json` |
| `FONNTE_TOKEN` `FONNTE_TOKEN_SECONDARY` `FONNTE_TOKENS` `FONNTE_GROUP_ID` | OTP & notif WhatsApp | akun + device Fonnte baru |
| `RESEND_API_KEY` `RESEND_FROM_EMAIL` `RESEND_FROM_NAME` `RESEND_REPLY_TO` | email | Resend, verifikasi domain email baru |

### Pembayaran
| Env | Fungsi | Catatan |
|---|---|---|
| `APPLE_SHARED_SECRET` `APPLE_BUNDLE_ID` `APPLE_IAP_PRODUCT_IDS` | IAP iOS (wajib di App Store) | App Store Connect — untuk subscription pakai **auto-renewable subscription**, product id baru |
| `NOBU_QRIS_ENABLED` | toggle QRIS kasir (pembayaran pelanggan laundry) | `false` sampai merchant Nobu siap |
| `NOBU_BASE_URL` `NOBU_CLIENT_ID` `NOBU_CLIENT_SECRET` `NOBU_PARTNER_ID` `NOBU_MERCHANT_ID` `NOBU_SUB_MERCHANT_ID` `NOBU_STORE_ID` `NOBU_TERMINAL_ID` `NOBU_CHANNEL_ID` `NOBU_IP_ADDRESS` | Nobu SNAP QRIS | onboarding merchant Nobu baru |
| `NOBU_PRIVATE_KEY_PATH` (lokal) / `NOBU_PRIVATE_KEY` (CI) | key RSA SNAP | generate pasangan key baru, daftarkan public key ke Nobu |
| `NOBU_QR_VALID_SECONDS` `NOBU_PLATFORM_FEE_PERCENT` | durasi QR, fee platform | konfigurasi bisnis |

### Opsional
| Env | Fungsi |
|---|---|
| `GEMINI_API_KEY` `GEMINI_MODEL` | fitur AI Analyst di admin |
| `AI_DB_DSN` | user MySQL **read-only** untuk AI Analyst |
| `MYSQL_NETWORK_NAME` | nama docker network MySQL di server |
| `APP_NAME` | `Piposmart Pro` (sudah diganti dari `AYOCUCI_API_HOST`) |
| `*_TEST_DSN`, `NOTIFICATION_CACHE_TEST_*` | hanya untuk test integrasi |

### Hapus / tidak dipakai lagi
- Paket & top-up koin (Midtrans/transfer manual untuk koin), product id IAP `id.piposmart.pro.coin.*` → diganti subscription (lihat §5).

---

## 2. App Flutter (`app/`)

`dart_defines/dev.json` & `prod.json` (dipakai `flutter run --dart-define-from-file=...`):
| Key | Dev | Prod |
|---|---|---|
| `APP_ENV` | `development` | `production` |
| `API_BASE_URL` | `https://api-dev.piposmart.example/api/v1` | `https://api.piposmart.example/api/v1` |
| `API_PLAIN_URL` | `https://api-dev.piposmart.example` | `https://api.piposmart.example` |
| `WS_BASE_URL` | `wss://api-dev.piposmart.example/api/v1/ws` | `wss://api.piposmart.example/api/v1/ws` |
| `APP_IS_ANDROID` | `true`/`false` per build | sama |

✅ Default hardcode domain di `lib/core/utils/api_client.dart` & `lib/core/service/socket_service.dart` sudah diganti ke placeholder `api.piposmart.example`; header cache jadi `x-piposmart-cache`. `GOOGLE_CLIENT_ID` juga bisa di-set lewat dart-define.

File/akun non-env (bukan `.env`, tapi wajib baru):
| Item | Lokasi |
|---|---|
| Firebase config | `android/app/google-services.json`, `ios/Runner/GoogleService-Info.plist`, `macos/Runner/GoogleService-Info.plist`, `lib/firebase_options.dart` → `flutterfire configure` di project Firebase baru (nilai rahasia sudah diganti placeholder — tetap timpa dengan hasil flutterfire) |
| Google Sign-In | OAuth client Android (SHA-1 debug+release), iOS (reversed client id di `Info.plist`), Web (= `GOOGLE_CLIENT_ID` API) |
| Android signing | `android/key.properties` + keystore baru (jangan commit) |
| iOS signing | Apple Team, bundle id, provisioning, App Store Connect app baru |
| Bundle / package id | `id.piposmart.pro.app` → mis. `id.piposmart.pro` (Android `build.gradle.kts`, iOS `project.pbxproj`) |

## 3. Admin Web (`admin-web/`)
| Env | Isi |
|---|---|
| `NEXT_PUBLIC_API_URL` | `https://api.piposmart.example/api/v1` |

✅ Fallback hardcode di admin-web sudah diganti ke `https://api.piposmart.example/api/v1`.

## 4. CI/CD (GitHub Actions — repo baru)
Workflow sudah dimatikan (`*.yml.disabled`). Saat repo baru siap, isi:
- **Secrets**: semua env rahasia API di atas + `SSH_HOST` `SSH_PORT` `SSH_USER` `SSH_KEY`/`SSH_PRIVATE_KEY_B64` `DEPLOY_PATH`.
- **Vars**: `DOMAIN` `DEPLOY_HOST` `CONTAINER_NAME` (mis. `Piposmart-API`, `Piposmart-Admin-Web`) `NEXT_PUBLIC_API_URL` `OSS_*` non-rahasia `NOBU_BASE_URL` `NOBU_IP_ADDRESS` `RESEND_FROM_NAME` `RESEND_REPLY_TO` `GEMINI_MODEL` `APPLE_BUNDLE_ID` `APPLE_IAP_PRODUCT_IDS` `FONNTE_GROUP_ID` `MYSQL_NETWORK_NAME` `STORAGE_DRIVER`.
- Server baru (bukan `187.127.109.86`), DNS `api.`, `api-dev.`, `admin.`.

## 5. Checklist akun baru
- [ ] Domain + DNS (api, api-dev, admin, email)
- [ ] VPS + MySQL + Redis (dev & prod)
- [ ] Alibaba OSS bucket
- [ ] Firebase project (Android, iOS, macOS app)
- [ ] Google Cloud OAuth clients
- [ ] Fonnte device
- [ ] Resend + verifikasi domain
- [ ] Apple Developer + App Store Connect (subscription products)
- [ ] Google Play Console (+ Play Billing kalau subscription Android lewat Play)
- [ ] Nobu QRIS merchant (opsional di awal)
- [ ] Gemini API key (opsional)

---

## 6. Dampak ganti Koin → Subscription/Membership

Footprint koin: **api 72 file, app 70 file, admin-web 40 file**. Saldo disimpan di `outlet.ot_koin`, dipotong di `koin_service.go`.

| Bagian | Sekarang (koin) | Jadi (subscription) |
|---|---|---|
| Model | `koin_paket`, `top_up`, `history_koin`, `owner_coin_catalog`, `economy_config`, `outlet.ot_koin` | `plan` (nama, harga, periode, fitur/limit), `subscription` (outlet, plan, status, `started_at`, `expires_at`, auto-renew), `subscription_payment` |
| Gate akses | cek saldo koin & potong per pemakaian | middleware cek `subscription.status = active && expires_at > now` per outlet + grace period |
| Pembayaran | top-up Midtrans / transfer manual + kode unik / IAP consumable | RevenueCat: **IAP auto-renewable** (iOS) + Google Play Billing (Android); webhook RevenueCat perpanjang `expires_at` |
| App | `screens/settings/koin/*` (10 screen) | halaman pilih plan, status membership, riwayat tagihan, renew |
| Admin web | `economy`, `coin-ledger`, `topups`, `packages` | kelola plan, daftar subscriber, perpanjang/override manual |
| Lain | voucher, referral, trial, reset data, laporan admin ikut pakai koin | disesuaikan ke diskon plan / bonus hari aktif |

Catatan: menu `subscriptions/` & `packages/` sudah ada di admin-web — perlu dicek apakah bisa jadi titik awal.

## 7. Placeholder yang dipakai di kode (cari & ganti saat nilai final ada)
| Placeholder | Ganti dengan |
|---|---|
| `piposmart.example` (`api.`, `api-dev.`, email `@piposmart.example`) | domain final |
| `id.piposmart.pro` / `id.piposmart.pro.app` | package & bundle id final (Android, iOS, IAP product id) |
| `piposmart-pro-placeholder` | Firebase project id |
| `FIREBASE_API_KEY_PLACEHOLDER`, app id `1:000000000000:...`, sender `000000000000` | hasil `flutterfire configure` |
| `GOOGLE_WEB_CLIENT_ID_PLACEHOLDER`, `GOOGLE_REVERSED_CLIENT_ID_PLACEHOLDER` | OAuth client Google |
| `GOOGLE_MAPS_API_KEY_PLACEHOLDER` | Google Maps key (AndroidManifest, AppDelegate.swift) |
| `ghcr.io/OWNER/piposmart-api` | registry image repo baru |
| `CHANGE_ME` di `.env` | password DB |

`grep -rn "PLACEHOLDER\|piposmart.example\|OWNER/" api app admin-web` untuk lihat semua.

## 8. Subscription per outlet (RevenueCat)
| Env | Lokasi | Isi |
|---|---|---|
| `REVENUECAT_SECRET_API_KEY` | api | Secret API key (v1) dari RevenueCat → Project settings → API keys. Dipakai untuk verifikasi klaim pembelian |
| `REVENUECAT_API_BASE_URL` | api | default `https://api.revenuecat.com/v1` |
| `REVENUECAT_IOS_API_KEY` | app dart_defines | public SDK key `appl_...` (dev boleh pakai `test_...` Test Store) |
| `REVENUECAT_ANDROID_API_KEY` | app dart_defines | public SDK key `goog_...` |

Produk store (consumable / non-renewing), harus sama di App Store Connect, Play Console, dan RevenueCat:
Basic `_9m,_12m,_18m,_24m`, Business `_6m,_9m,_12m,_18m,_24m`, Pro `_1m,_6m,_9m,_12m,_18m,_24m` (15 produk, prefix `id.piposmart.pro.{basic,business,pro}`). Bonus bulan (mis. 12+2) disimpan di kolom `pp_bonus_months`, lihat `api/internal/database/subscription_seed.go`.
App wajib memanggil `Purchases.logIn("owner_<user_id>")` (nilai dikembalikan `GET /subscriptions/status` sebagai `revenuecat_user`).

## 9. Sementara (wajib diganti sebelum rilis)
| Item | Status |
|---|---|
| Google Maps API key (`AndroidManifest.xml`, `AppDelegate.swift`) | Sementara memakai key project Google Cloud AyoCuci (2026-12-01). Ganti dengan key dari project `piposmart-pro-ea032` sebelum rilis, dibatasi ke `id.piposmart.pro.app`. |
