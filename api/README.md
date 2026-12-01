# Piposmart Pro API

Backend Go (Gin + GORM) untuk Piposmart Pro: REST API di `/api/v1`, WebSocket di `/api/v1/ws`, health check di `/health`.

## Stack

- Go 1.25, Gin, GORM, MySQL 8, Redis 7
- Firebase Admin (FCM), Fonnte (WhatsApp), Resend (email), RevenueCat (verifikasi pembelian)
- Storage file: disk lokal (`uploads/`) atau Alibaba OSS

## Menjalankan lokal

```bash
docker compose -f docker-compose.local.yml up -d   # MySQL + Redis
cp .env.local.example .env                          # lalu isi
go run ./cmd/api
```

Minimal yang wajib di `.env`: `DB_DSN`, `JWT_SECRET`, `REDIS_ADDR`. Layanan lain (Fonnte, Resend, Firebase, RevenueCat, OSS) boleh kosong; fiturnya saja yang tidak aktif.

Saat start, API menjalankan `AutoMigrate` dan migrasi terlacak (`ac_data_migrations`), jadi database kosong langsung siap dipakai.

### Super admin pertama

Dibuat hanya jika tabel admin masih kosong **dan** env berikut diisi (password min. 12 karakter):

```env
SEED_ADMIN_EMAIL=admin@contoh.com
SEED_ADMIN_PASSWORD=...
```

## Test

```bash
JWT_SECRET=test go test ./internal/...
```

## Struktur

```
cmd/api/              entrypoint
internal/route/v1/    definisi rute
internal/controller/  handler HTTP
internal/service/     logika bisnis (subscription_service.go = membership)
internal/model/       model GORM
internal/middleware/  JWT, izin role, gate paket (RequireAddon)
internal/thirdparty/  fonnte, resend, revenuecat
```

## Membership

- Paket & produk di-seed oleh `internal/database/subscription_seed.go`.
- `POST /api/v1/subscriptions/claim` — app mengirim transaksi; API memverifikasi ke RevenueCat (`REVENUECAT_SECRET_API_KEY`, key **V1**) lalu menambah masa aktif outlet. Idempoten per `transaction_id`.
- `GET /api/v1/subscriptions/status` — status, paket, fitur dan batas outlet.
- Fitur per paket dikunci dengan `middleware.RequireAddon(...)` (respons `402`, kode `ADDON_REQUIRED`).

## Storage OSS (prod)

```env
STORAGE_DRIVER=oss
OSS_ENDPOINT=https://oss-ap-southeast-3.aliyuncs.com
OSS_BUCKET=...
OSS_ACCESS_KEY_ID=...
OSS_ACCESS_KEY_SECRET=...
OSS_PREFIX=uploads
OSS_OBJECT_ACL=public-read
OSS_PUBLIC_BASE_URL=...
```

## Deploy

Lewat GitHub Actions di root repo (`deploy-api-dev.yml`, `deploy-api-prod.yml`). Lihat [README utama](../README.md#cicd).
