# Security Checklist — Piposmart Pro

Checklist 20 poin sebelum launch, dengan status hasil audit kode. Status:
- **Aman**: sudah diterapkan dan diverifikasi di kode.
- **Diperbaiki**: ditambahkan atau diubah pada branch `codex/security-checklist`.
- **Perlu tindak lanjut**: sebagian sudah aman, sisanya butuh keputusan atau infrastruktur.

| # | Poin | Status | Bukti / catatan |
|---|------|--------|-----------------|
| 1 | API key aman | Aman | Kunci pihak ketiga (Fonnte, Resend, Gemini, RevenueCat, OSS) hanya dibaca dari env. Tidak ada di kode. |
| 2 | `.env` jangan public | Aman | `.env` dan `.env.*` di `.gitignore` (root, `api/`, `app/`). Tidak ada file env yang ter-track. |
| 3 | Tidak ada hardcode secret | Aman | Pencarian pola `password/secret/token/api_key = "..."` di `api/` tidak menemukan nilai. |
| 4 | Cek secret di git | Aman | Tidak ada `.env`, kunci `.pem/.p12`, atau JSON service account yang ter-track. Disarankan tetap menjalankan `gitleaks` di CI. |
| 5 | Debug mode OFF | **Diperbaiki** | `cmd/api/main.go`: `gin.SetMode(gin.ReleaseMode)` kecuali `ENV=development/local/dev`. |
| 6 | Error tidak bocor | **Diperbaiki** | `utils/response.go`: respons 5xx selalu pesan generik; detail asli hanya di log server. Pesan 4xx tetap. |
| 7 | Validasi input | Aman (sebagian) | Request memakai `binding:` (gin validator) di sebagian besar handler. Handler lain memvalidasi manual. |
| 8 | Sanitasi input | Perlu tindak lanjut | Nilai teks disimpan apa adanya dan dirender sebagai data JSON. Tidak ada HTML dirender di server. Pembersihan teks bebas per field belum dilakukan. |
| 9 | Anti SQL injection | Aman | Query memakai placeholder `?`. Satu konkatenasi di `subscription_service.go` memakai konstanta internal, bukan input pengguna. |
| 10 | Anti XSS | Aman | API hanya mengembalikan JSON. `admin-web` dan `frontend` tidak memakai `innerHTML`/`dangerouslySetInnerHTML`. |
| 11 | Server-side auth | Aman | Semua rute terproteksi memakai `JWTAuth`. Validasi sesi dicek di server (`token_version`, `usr_session_version`). |
| 12 | Cek akses user | Perlu tindak lanjut | Filter outlet ada di sebagian query. Audit menyeluruh per endpoint (kepemilikan data antar outlet) belum selesai. |
| 13 | Role admin aman | Aman | Rute admin memakai `MasterAdminOnly()` dan `AdminPermission(...)`. |
| 14 | DB tidak public | Aman | `deploy/prod/infra.compose.yml`: MySQL hanya di network internal, tanpa `ports`. Hanya Traefik yang membuka 80/443. |
| 15 | Permission DB ketat | Perlu tindak lanjut | User aplikasi hanya punya akses ke `piposmart_db`. Belum dibatasi ke privilege minimum (`SELECT, INSERT, UPDATE, DELETE`) dan belum ada user terpisah untuk migrasi. |
| 16 | Hash password | Aman | bcrypt (`utils.HashPassword`, DefaultCost). |
| 17 | Session aman | **Diperbaiki (sebagian)** | Satu sesi per akun, logout mencabut sesi, login terkunci per email. Masa berlaku token masih 7 hari (`config/jwt.go`). Disarankan dipersingkat dengan refresh token. |
| 18 | Reset password aman | Aman | Token pemulihan sekali pakai dan kedaluwarsa 15 menit. OTP dibatasi 5 percobaan. |
| 19 | Batasi upload file | **Diperbaiki** | Batas 5 MB per gambar, batas dimensi (25 MP) sebelum decode penuh, batas body 12 MB untuk semua request. |
| 20 | Scan upload file | Perlu tindak lanjut | Isi file divalidasi dengan decoder gambar dan di-encode ulang (metadata ikut hilang). Pemindaian malware (mis. ClamAV) belum ada. |

## Tambahan yang ditemukan saat audit

| Poin | Status | Catatan |
|------|--------|---------|
| CORS dengan kredensial | **Diperbaiki** | Sebelumnya setiap `Origin` dipantulkan dengan `Allow-Credentials: true`. Sekarang hanya origin di `ALLOWED_ORIGINS` (dipisah koma). Jika env kosong, perilaku lama dipertahankan dan perlu diisi sebelum launch. |
| Batas body request | **Diperbaiki** | `http.MaxBytesReader` 12 MB untuk semua rute. |
| Header keamanan | Diperbaiki (sebelumnya) | HSTS, `nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy` (`middleware/security_headers.go`). |
| Penguncian login | Diperbaiki (sebelumnya) | 5 kegagalan per email mengunci 15 menit (`middleware/login_lockout.go`). |
| Rate limit | Diperbaiki (sebelumnya) | Per IP untuk login dan lupa password, dengan IP asli dari `CF-Connecting-IP`. |
| Idempotensi pembayaran | Diperbaiki (sebelumnya) | `Idempotency-Key` pada `POST /transactions/payment`. |

## Langkah lanjutan sebelum launch

1. Isi `ALLOWED_ORIGINS` di server produksi dengan domain admin-web dan app yang sah.
2. Pastikan port API tidak terbuka langsung ke internet (syarat `CF-Connecting-IP`).
3. Persingkat masa berlaku JWT dan tambahkan refresh token.
4. Batasi privilege user database aplikasi, pisahkan user migrasi.
5. Tambahkan pemindaian malware untuk upload, atau batasi upload ke penyimpanan terisolasi.
6. Audit kepemilikan data per outlet di setiap endpoint (poin 12).
7. Jalankan `govulncheck` (Go) dan audit paket Flutter secara berkala.
