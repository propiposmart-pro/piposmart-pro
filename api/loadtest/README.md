# Load test k6 — alur kasir

Mensimulasikan kasir: login → daftar transaksi → buat transaksi → bayar.

## Persiapan
1. Install k6: `brew install k6` (macOS) — lihat https://k6.io/docs/get-started/installation/
2. **Pakai staging**, bukan production. Skrip membuat transaksi sungguhan.
   Isi staging dengan data sebesar produksi (puluhan ribu transaksi/outlet
   besar, ribuan pelanggan) supaya hasilnya realistis.
3. Siapkan akun uji. Salin `accounts.example.csv` ke `accounts.csv`
   (kolom `email,password`). Tiap akun harus sudah punya minimal 1 pelanggan,
   1 layanan beserta produk, dan 1 metode pembayaran Tunai.
   Idealnya 1 akun = 1 outlet berbeda (mis. 500-1000 outlet); bila akun lebih
   sedikit dari VU, beberapa VU berbagi outlet (meniru banyak perangkat per outlet).

## Menjalankan
```bash
# 1. Cek dulu dengan beban kecil (5 VU)
k6 run -e BASE_URL=https://staging-api.contoh.com/api/v1 -e ACCOUNTS=accounts.csv -e PROFILE=smoke k6-kasir.js

# 2. Sampai 1000 kasir
k6 run -e BASE_URL=... -e ACCOUNTS=accounts.csv -e PROFILE=mid k6-kasir.js

# 3. 500 -> 1500 -> 3000 -> 5000 kasir (~40 menit)
k6 run -e BASE_URL=... -e ACCOUNTS=accounts.csv -e PROFILE=full k6-kasir.js
```
Satu mesin biasa kuat untuk sekitar 1000-2000 VU. Untuk 5000 VU, pakai mesin
lebih besar atau k6 cloud / beberapa mesin agar generator beban bukan
bottleneck (pantau CPU mesin k6, harus < 80%).

## Catatan rate limit login
Login dibatasi 10x/menit per IP. Karena semua VU berasal dari satu IP, login
akan kena HTTP 429 (dihitung di metrik `rate_limited_429`; VU menunggu lalu
mencoba lagi). Pilihan:
- Biarkan; pemanasan login 5000 akun jadi lambat. Cocok hanya untuk uji kecil.
- Di **staging**, jalankan API di belakang proxy tepercaya lalu pakai
  `-e FAKE_XFF=1` agar tiap VU terlihat berasal dari IP berbeda.
- Atau pecah beban ke beberapa mesin k6 (IP berbeda).
Jangan melonggarkan rate limit di production hanya untuk tes.

## Yang dipantau selama tes
- Hasil k6: `t_list_transaksi`, `t_buat_transaksi`, `t_bayar` (p95), `http_req_failed`, `flow_ok`.
  Ambang bawaan: p95 list < 800 ms, buat/bayar < 1500 ms, gagal < 1%.
- MySQL: `SHOW PROCESSLIST`, `Threads_connected` (batas koneksi), slow query log
  (`long_query_time=0.5`), CPU dan IOPS disk.
- API: CPU/RAM, jumlah goroutine, log error 5xx.
- Redis: latensi dan koneksi.

## Cara membaca hasil
Naikkan beban bertahap. Titik kapasitas = tahap terakhir sebelum p95 melewati
ambang atau error melewati 1%. Lihat komponen mana yang jenuh lebih dulu
(CPU API, koneksi/CPU MySQL, atau generator k6) lalu perbaiki yang itu dan ulangi.
Kalau `DB_MAX_OPEN_CONNS` terlalu kecil, p95 naik padahal CPU MySQL masih rendah.
