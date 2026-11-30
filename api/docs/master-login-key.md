# Master key untuk login owner

Master Admin mengelola kunci lewat Settings > Master Key Login Owner. Endpoint
pengelola ada di `/api/v1/admin/master-login-key`: GET untuk status/audit,
POST untuk menyimpan/mengganti, DELETE untuk menonaktifkan. Master mengetik kunci
pilihannya sendiri dengan body POST `{"master_key":"<kunci-pilihan-master>"}`.
DELETE tidak memerlukan body. Tidak ada verifikasi ulang password admin.
Status master tetap diperiksa dari database, tidak hanya permission token.

Kunci minimal 8 karakter dan maksimal 72 byte, tidak boleh hanya spasi. Kunci
tidak dipangkas atau diubah server. Database hanya menyimpan hash bcrypt dan
versi kunci di `ac_master_login_key`, terpisah dari app settings publik. Nilai
asli tidak dikembalikan API dan tidak disimpan di browser storage.

Login menggunakan endpoint biasa `/api/v1/auth/login`, dengan email owner dan
kunci pada field `password`, tanpa awalan khusus. Password asli dicek lebih dulu;
jika tidak cocok, server memeriksa master key melalui limiter Redis. Kunci tidak
berlaku untuk akun admin atau pegawai, owner nonaktif, atau owner yang seluruh
outletnya nonaktif. Akun owner tanpa outlet tetap mengikuti onboarding biasa.

Sesi kunci ditandai dengan claim `master_key_version` dan berlaku maksimal dua
jam. Refresh token dan pindah outlet mempertahankan versi serta deadline awal.
Middleware memeriksa versi aktif dari database setiap request; rotasi atau
penonaktifan mencabut sesi kunci lama tanpa mencabut sesi password biasa.

Percobaan fallback kunci dan perubahan konfigurasi dibatasi Redis (20 percobaan per 15
menit per identitas/IP). Jika Redis gagal, jalur master key ditutup; login biasa
tidak tergantung limiter ini. Pemakaian yang berhasil wajib tersimpan di
`ac_master_login_audit` sebelum token dikembalikan. Audit mencatat email/owner,
IP, user agent, versi, serta master pembuat kunci. Pengelola kunci bukan bukti
identitas orang yang memasukkan shared key; UI menjelaskan perbedaan tersebut.

Tidak ada perubahan skema dari implementasi sebelumnya. Kunci generator lama
tetap berlaku sampai diganti atau dinonaktifkan. Jangan rollback
ke API lama yang belum memahami claim ini saat ada sesi kunci aktif; rollback
harus tetap mempertahankan pemeriksaan sesi master key.

Pengujian: `JWT_SECRET=<test-secret> go test ./internal/service ./internal/controller/... ./internal/route/v1 ./internal/utils`.
Tes database memakai `MASTER_LOGIN_TEST_DSN` dan wajib database terisolasi
bernama mengandung `masterkey_test`; jangan arahkan ke database aplikasi.
