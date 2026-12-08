# Arsitektur Performa dan Skalabilitas Piposmart

Dokumen ini menjadi acuan untuk menjaga aplikasi tetap responsif ketika jumlah
outlet, transaksi, dan pengguna meningkat.

## Arsitektur target

```text
Mobile App
    ↓
CDN / Load Balancer
    ↓
API Server stateless (multiple instances)
    ↓
Redis / cache terpusat
    ↓
Database primary + read replica
    ↓
Queue / worker untuk proses berat
```

## Prinsip utama

### 1. API stateless dan horizontal scaling

API tidak boleh menyimpan state sesi di memory instance tertentu. Request harus
bisa dilayani instance API mana pun. Load balancer dapat menambah atau
mengurangi instance berdasarkan CPU, memory, jumlah request, dan latency.

### 2. Cache

Data yang sering dibaca dapat menggunakan cache dengan TTL, terutama:

- profil outlet;
- summary dashboard;
- daftar layanan;
- konfigurasi aplikasi;
- jumlah/status pesanan.

Cache harus memiliki invalidasi ketika data sumber berubah. Cache lokal aplikasi
dapat digunakan untuk fallback, sedangkan Redis menjadi cache bersama ketika
API sudah berjalan lebih dari satu instance.

### 3. Database

Semua list besar harus menggunakan pagination. Query harus menggunakan index
sesuai filter utama dan menghindari `SELECT *` tanpa batas.

Contoh pola yang disarankan:

```sql
SELECT ...
FROM transaksi
WHERE outlet_id = ?
ORDER BY created_at DESC
LIMIT 20 OFFSET 0;
```

Untuk skala lebih besar, laporan baca dapat diarahkan ke read replica atau
database laporan terpisah agar tidak mengganggu transaksi.

### 4. Proses asynchronous

Export Excel/PDF, pengiriman email/notifikasi, rekap besar, resize gambar, dan
sinkronisasi tidak boleh menahan request pengguna.

```text
User meminta export
    ↓
API membuat job
    ↓
API langsung mengembalikan job_id
    ↓
Worker memproses job
    ↓
User menerima notifikasi/link hasil
```

### 5. Timeout dan ketahanan API

Setiap request harus memiliki timeout. Retry harus terbatas dan menggunakan
backoff. Untuk dependency yang gagal, gunakan circuit breaker dan fallback ke
cache jika datanya masih layak digunakan.

Target awal:

- timeout request: 5–15 detik sesuai jenis endpoint;
- retry maksimal: 1–2 kali untuk request aman/idempotent;
- transaksi tidak boleh diulang tanpa idempotency key;
- endpoint laporan boleh menggunakan data cache saat database sedang sibuk.

### 6. Performa mobile

Mobile app harus menampilkan UI lebih dahulu, memuat data penting terlebih
dahulu, dan menunda data tambahan. Gunakan cache lokal, skeleton loading, dan
lazy loading. Jangan membuat semua tab melakukan request ketika aplikasi baru
dibuka.

### 7. Realtime

WebSocket dan push notification harus menggunakan debounce/coalescing agar
banyak event tidak menghasilkan banyak request refresh. Reconnect harus
menggunakan exponential backoff.

### 8. Proteksi overload

Gunakan rate limiting per user/IP, response `429` saat batas tercapai, antrean
untuk pekerjaan berat, dan prioritas lebih tinggi untuk transaksi dibanding
laporan atau export.

## Status implementasi di repository

### Sudah diterapkan

- Lazy loading tab utama, termasuk Transaksi dan Status.
- Request profil outlet duplikat pada halaman Laporan dihapus.
- Request Settings dijalankan paralel.
- Cache summary laporan tersedia.
- Deduplikasi GET yang sedang berjalan tersedia di `ApiClient`.
- Index database untuk query laporan ditambahkan melalui tracked migration.
- Logging latency GET tersedia pada debug log aplikasi.
- Middleware monitoring backend tersedia melalui endpoint internal `/metrics`
  dengan request count, error count, dan estimasi p50/p95/p99 latency per route.

### Sudah tersedia secara kondisional

- Redis client dan cache terpusat sudah tersedia di backend.
- Rate limiting login/registrasi sudah tersedia.
- Rate limiting dapat memakai Redis lintas instance melalui `SharedCounter`.
- Idempotency transaksi sudah memiliki dukungan Redis dengan fallback memory.

Redis harus aktif dan dikonfigurasi melalui `REDIS_ADDR`, `REDIS_USERNAME`,
`REDIS_PASSWORD`, dan `REDIS_DB` agar mode multi-instance benar-benar aktif.

### Belum diterapkan

- Pagination menyeluruh untuk semua menu master.
- Background worker untuk export dan pekerjaan berat.
- Circuit breaker dan rate limiting production-wide.
- Monitoring server p50/p95/p99, error rate, slow query, dan queue length.
- Read replica atau database laporan terpisah.
- Pemisahan service transaksi dan laporan.
- Load test staging berkala dengan k6.

## Urutan roadmap

1. Terapkan pagination pada pelanggan, layanan, pegawai, transaksi, dan laporan.
2. Tambahkan cache lokal dengan invalidasi berbasis outlet dan event perubahan.
3. Tambahkan deduplikasi/in-flight guard pada setiap provider.
4. Tambahkan rate limiting dan metrik latency di API.
5. Pindahkan export ke queue/worker.
6. Pasang Redis setelah API dijalankan lebih dari satu instance.
7. Tambahkan read replica ketika beban laporan mulai mengganggu transaksi.
8. Jalankan load test k6 di staging sebelum peningkatan trafik besar.

## Target operasional awal

- p95 endpoint transaksi biasa < 800 ms;
- p95 pembuatan transaksi < 1,5 detik;
- error rate API < 1%;
- tidak ada query list tanpa batas pada endpoint produksi;
- cache hit rate endpoint master dan dashboard dipantau;
- setiap export besar diproses asynchronous.

## Catatan deployment

Redis, worker, load balancer, read replica, dan monitoring membutuhkan perubahan
konfigurasi deployment serta resource server. Aktifkan bertahap di staging,
lakukan load test, lalu promosikan ke production dengan rollback plan.
