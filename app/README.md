# Piposmart Pro — App

Aplikasi Flutter untuk owner dan pegawai laundry: transaksi, pelanggan, laporan, pegawai, inventory, dan membership outlet.

- Package / bundle ID: `id.piposmart.pro.app` (flavor `dev` menambah `.dev`)
- State management: Provider
- Firebase project: `piposmart-pro-ea032`
- Pembelian membership: RevenueCat (`purchases_flutter`)

## Menjalankan

Semua konfigurasi environment ada di `dart_defines/dev.json` dan `dart_defines/prod.json`.

```bash
./scripts/run_dev.sh -d <device-id>     # flavor dev  -> api-dev.piposmart.com
./scripts/run_prod.sh -d <device-id>    # flavor prod -> api.piposmart.com
```

Emulator Android: `~/Library/Android/sdk/emulator/emulator -avd Pixel_9 &`

Perubahan di `dart_defines/*.json` atau `AndroidManifest.xml` butuh jalan ulang penuh (`q` lalu jalankan lagi); hot restart (`R`) tidak cukup.

## dart_defines

| Key | Keterangan |
|---|---|
| `API_BASE_URL`, `API_PLAIN_URL`, `WS_BASE_URL` | alamat backend (`WS_BASE_URL` berakhiran `/api/v1/ws`) |
| `GOOGLE_CLIENT_ID` | Web client ID OAuth dari Firebase (untuk Google Sign-In) |
| `REVENUECAT_ANDROID_API_KEY` / `REVENUECAT_IOS_API_KEY` | `test_...` (Test Store) di dev, `goog_...` / `appl_...` di prod |

## Build rilis

- **Android (CI):** jalankan workflow **Build Android (AAB)** di GitHub, pilih backend `dev` atau `prod`, unduh artifact `.aab`.
- **Android (lokal):** butuh `android/key.properties` (tidak di-commit) yang menunjuk ke upload keystore.
  ```bash
  flutter build appbundle --release --flavor prod --dart-define-from-file=dart_defines/prod.json
  ```
- **iOS:** `./scripts/build_ios_prod.sh` (butuh akun Apple Developer Piposmart).

## Google Sign-In

SHA-1 yang sudah terdaftar di Firebase: keystore debug laptop dev dan upload keystore. Build dari mesin lain atau signing key Play App Signing perlu ditambahkan SHA-1-nya di Firebase.
