-- Tambahkan rak default 1, 2, 3 untuk outlet yang belum punya rak sama sekali.
-- Outlet yang sudah punya rak tidak diubah. Aman dijalankan ulang (hanya menyasar outlet tanpa rak).
-- Jalankan sekali terhadap database aplikasi setelah API baru di-deploy.

-- 1. Cek dulu: outlet mana saja yang akan terisi
SELECT ot.ot_id, ot.ot_nama
FROM ac_outlet ot
WHERE NOT EXISTS (SELECT 1 FROM ac_rak rk WHERE rk.rk_outlet = ot.ot_id);

-- 2. Isi rak default (ID mengikuti format RK.<outlet>.<nomor 2 digit>)
INSERT INTO ac_rak (rk_id, rk_outlet, rk_nama, rk_keterangan, rk_status, rk_created, rk_userupdate_type)
SELECT CONCAT('RK.', ot.ot_id, '.01'), ot.ot_id, '1', '', 1, NOW(), 'system'
FROM ac_outlet ot
WHERE NOT EXISTS (SELECT 1 FROM ac_rak rk WHERE rk.rk_outlet = ot.ot_id);

INSERT INTO ac_rak (rk_id, rk_outlet, rk_nama, rk_keterangan, rk_status, rk_created, rk_userupdate_type)
SELECT CONCAT('RK.', ot.ot_id, '.02'), ot.ot_id, '2', '', 1, NOW(), 'system'
FROM ac_outlet ot
WHERE ot.ot_id IN (SELECT rk_outlet FROM ac_rak WHERE rk_nama = '1' AND rk_userupdate_type = 'system')
  AND NOT EXISTS (SELECT 1 FROM ac_rak rk WHERE rk.rk_outlet = ot.ot_id AND rk.rk_nama = '2');

INSERT INTO ac_rak (rk_id, rk_outlet, rk_nama, rk_keterangan, rk_status, rk_created, rk_userupdate_type)
SELECT CONCAT('RK.', ot.ot_id, '.03'), ot.ot_id, '3', '', 1, NOW(), 'system'
FROM ac_outlet ot
WHERE ot.ot_id IN (SELECT rk_outlet FROM ac_rak WHERE rk_nama = '1' AND rk_userupdate_type = 'system')
  AND NOT EXISTS (SELECT 1 FROM ac_rak rk WHERE rk.rk_outlet = ot.ot_id AND rk.rk_nama = '3');

-- 3. Verifikasi: setiap outlet seharusnya punya 3 rak (1, 2, 3)
SELECT rk_outlet, COUNT(*) AS jumlah_rak FROM ac_rak GROUP BY rk_outlet;
