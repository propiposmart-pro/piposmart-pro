-- Isi ii_last_purchase_total yang masih 0 dari riwayat stok masuk/stok awal terakhir
-- yang punya total pembelian (nominal yang sama dengan pengeluaran).
-- Item yang sudah punya nilai tidak diubah. Hanya menyentuh ii_last_purchase_total.
--
-- Wajib: backup database dulu. Jalankan bagian 1 (cek), periksa hasilnya,
-- baru jalankan bagian 2 (update). Aman dijalankan ulang (yang sudah terisi tidak diubah).

-- 1. Cek dulu: item yang akan diisi beserta nilai barunya
SELECT i.ii_id, i.ii_name, i.ii_last_purchase_total AS sekarang,
       (SELECT m.ism_purchase_total FROM ac_inventory_stock_movement m
         WHERE m.ism_item_id = i.ii_id AND m.ism_purchase_total > 0
         ORDER BY m.ism_created DESC LIMIT 1) AS nilai_baru
FROM ac_inventory_item i
WHERE i.ii_last_purchase_total = 0
  AND EXISTS (SELECT 1 FROM ac_inventory_stock_movement m
              WHERE m.ism_item_id = i.ii_id AND m.ism_purchase_total > 0);

-- 2. Update
UPDATE ac_inventory_item i
SET i.ii_last_purchase_total = (
  SELECT m.ism_purchase_total FROM ac_inventory_stock_movement m
  WHERE m.ism_item_id = i.ii_id AND m.ism_purchase_total > 0
  ORDER BY m.ism_created DESC LIMIT 1)
WHERE i.ii_last_purchase_total = 0
  AND EXISTS (SELECT 1 FROM ac_inventory_stock_movement m
              WHERE m.ism_item_id = i.ii_id AND m.ism_purchase_total > 0);
