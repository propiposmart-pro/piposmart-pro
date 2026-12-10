-- =====================================================================
-- Penomoran ulang transaksi: TRX/{OUTLET}/{YYYYMMDD}{SEQ4}  ->  TRX/{OUTLET}/{N}
--
-- JANGAN dijalankan di produksi sebelum:
--   1. Backup database penuh sudah dibuat dan sudah diuji bisa dipulihkan.
--   2. Skrip ini sudah dijalankan dan diperiksa di salinan database.
--   3. Aplikasi dan API dimatikan selama skrip berjalan (maintenance window).
--
-- Tabel yang merujuk ac_transaksi.tr_id (dicocokkan dengan model GORM):
--   ac_detail_transaksi (dtr_transaksi, dtr_id prefix DTRX/)
--   ac_item_transaksi   (itr_transaksi, itr_id prefix ITRX/)
--   ac_dp_transaksi     (dptr_transaksi, dptr_id prefix DPTRX/)
--   ac_log_transaksi    (lr_transaksi, lr_id prefix LTRX/, lr_detail_transaksi -> dtr_id)
-- =====================================================================

SET SESSION FOREIGN_KEY_CHECKS = 0;
START TRANSACTION;

-- 1. Peta ID transaksi lama -> baru, diurutkan per outlet berdasarkan waktu dibuat.
DROP TABLE IF EXISTS ac_transaksi_renumber_map;
CREATE TABLE ac_transaksi_renumber_map (
  old_id VARCHAR(60) NOT NULL PRIMARY KEY,
  new_id VARCHAR(60) NOT NULL UNIQUE,
  outlet VARCHAR(20) NOT NULL,
  seq    BIGINT UNSIGNED NOT NULL
);

INSERT INTO ac_transaksi_renumber_map (old_id, new_id, outlet, seq)
SELECT tr_id,
       CONCAT('TRX/', tr_outlet, '/', rn),
       tr_outlet,
       rn
FROM (
  SELECT tr_id, tr_outlet,
         ROW_NUMBER() OVER (PARTITION BY tr_outlet ORDER BY tr_created, tr_id) AS rn
  FROM ac_transaksi
) numbered;

-- 2. Peta ID detail lama -> baru (dibutuhkan untuk lr_detail_transaksi).
DROP TABLE IF EXISTS ac_detail_renumber_map;
CREATE TABLE ac_detail_renumber_map (
  old_id VARCHAR(80) NOT NULL PRIMARY KEY,
  new_id VARCHAR(80) NOT NULL UNIQUE
);

INSERT INTO ac_detail_renumber_map (old_id, new_id)
SELECT d.dtr_id,
       CONCAT('DTRX/', m.new_id, SUBSTRING(d.dtr_id, LENGTH('DTRX/') + LENGTH(m.old_id) + 1))
FROM ac_detail_transaksi d
JOIN ac_transaksi_renumber_map m ON d.dtr_transaksi = m.old_id;

-- 3. Pemeriksaan sebelum mengubah apa pun: harus sama dengan jumlah baris asli.
SELECT (SELECT COUNT(*) FROM ac_transaksi) AS jumlah_transaksi,
       (SELECT COUNT(*) FROM ac_transaksi_renumber_map) AS jumlah_peta,
       (SELECT COUNT(*) FROM ac_detail_transaksi) AS jumlah_detail,
       (SELECT COUNT(*) FROM ac_detail_renumber_map) AS jumlah_peta_detail;

-- 4. Tabel anak: ID turunan ikut diganti prefiksnya.
UPDATE ac_log_transaksi l
JOIN ac_transaksi_renumber_map m ON l.lr_transaksi = m.old_id
SET l.lr_id = CONCAT('LTRX/', m.new_id, SUBSTRING(l.lr_id, LENGTH('LTRX/') + LENGTH(m.old_id) + 1)),
    l.lr_transaksi = m.new_id;

UPDATE ac_log_transaksi l
JOIN ac_detail_renumber_map dm ON l.lr_detail_transaksi = dm.old_id
SET l.lr_detail_transaksi = dm.new_id;

UPDATE ac_detail_transaksi d
JOIN ac_transaksi_renumber_map m ON d.dtr_transaksi = m.old_id
JOIN ac_detail_renumber_map dm ON dm.old_id = d.dtr_id
SET d.dtr_id = dm.new_id,
    d.dtr_transaksi = m.new_id;

UPDATE ac_item_transaksi i
JOIN ac_transaksi_renumber_map m ON i.itr_transaksi = m.old_id
SET i.itr_id = CONCAT('ITRX/', m.new_id, SUBSTRING(i.itr_id, LENGTH('ITRX/') + LENGTH(m.old_id) + 1)),
    i.itr_transaksi = m.new_id;

UPDATE ac_dp_transaksi p
JOIN ac_transaksi_renumber_map m ON p.dptr_transaksi = m.old_id
SET p.dptr_id = CONCAT('DPTRX/', m.new_id, SUBSTRING(p.dptr_id, LENGTH('DPTRX/') + LENGTH(m.old_id) + 1)),
    p.dptr_transaksi = m.new_id;

-- 5. Induk terakhir.
UPDATE ac_transaksi t
JOIN ac_transaksi_renumber_map m ON t.tr_id = m.old_id
SET t.tr_id = m.new_id;

-- 6. Penghitung per outlet mulai dari nomor terakhir yang dipakai.
INSERT INTO ac_transaksi_seq (ts_outlet, ts_last_seq)
SELECT outlet, MAX(seq) FROM ac_transaksi_renumber_map GROUP BY outlet
ON DUPLICATE KEY UPDATE ts_last_seq = GREATEST(ts_last_seq, VALUES(ts_last_seq));

-- 7. Pemeriksaan akhir: harus 0 semua.
SELECT COUNT(*) AS sisa_detail_yatim FROM ac_detail_transaksi d
  WHERE d.dtr_transaksi NOT IN (SELECT tr_id FROM ac_transaksi);
SELECT COUNT(*) AS sisa_item_yatim FROM ac_item_transaksi i
  WHERE i.itr_transaksi NOT IN (SELECT tr_id FROM ac_transaksi);
SELECT COUNT(*) AS sisa_dp_yatim FROM ac_dp_transaksi p
  WHERE p.dptr_transaksi NOT IN (SELECT tr_id FROM ac_transaksi);
SELECT COUNT(*) AS sisa_log_yatim FROM ac_log_transaksi l
  WHERE l.lr_transaksi NOT IN (SELECT tr_id FROM ac_transaksi);

-- Jika semua hasil di atas sesuai, jalankan COMMIT. Jika tidak, ROLLBACK.
-- COMMIT;
-- ROLLBACK;

SET SESSION FOREIGN_KEY_CHECKS = 1;
