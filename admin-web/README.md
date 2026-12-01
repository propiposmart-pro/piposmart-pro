# Piposmart Pro — Admin Web

Panel admin internal (Next.js 16, React 19, Tailwind, shadcn/ui): tenant & outlet, owner, membership & paket, notifikasi, konten, tutorial, dokumen legal, OTP log, dan manajemen admin.

## Menjalankan lokal

```bash
cp .env.example .env.local   # NEXT_PUBLIC_API_URL=http://localhost:8080/api/v1
npm install
npm run dev                  # http://localhost:3000
```

`NEXT_PUBLIC_API_URL` dibaca saat build, jadi image Docker dibangun per environment (lihat workflow deploy).

## Perintah

```bash
npm run lint
npm run build && npm run start
```

## Deploy

Lewat GitHub Actions di root repo (`deploy-admin-dev.yml`, `deploy-admin-prod.yml`):
dev → https://admin-dev.piposmart.com, prod → https://admin.piposmart.com.

Akun admin pertama dibuat oleh API dari `SEED_ADMIN_EMAIL` / `SEED_ADMIN_PASSWORD` (lihat [README API](../api/README.md#super-admin-pertama)).
