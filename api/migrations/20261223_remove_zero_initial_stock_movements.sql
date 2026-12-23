-- Hapus movement "Stok awal" bernilai 0 yang tercatat saat barang baru disimpan
-- tanpa stok awal. Movement ini tidak mengubah stok (stock_before = stock_after = 0),
-- hanya membuat riwayat menampilkan "Stok awal 0 pcs" yang membingungkan.
-- Stok masuk yang sebenarnya tetap tercatat sebagai movement "in" terpisah.
--
-- Wajib: backup database dulu. Jalankan bagian 1 (cek), periksa hasilnya,
-- baru jalankan bagian 2 (hapus). Aman dijalankan ulang (tidak ada yang tersisa setelah dihapus).

-- 1. Cek dulu: baris yang akan dihapus
SELECT ism_id, ism_item_id, ism_quantity, ism_stock_before, ism_stock_after, ism_note, ism_created
FROM ac_inventory_stock_movement
WHERE ism_type = 'initial'
  AND ism_quantity = 0
  AND ism_stock_before = 0
  AND ism_stock_after = 0
  AND ism_note = 'Stok awal';

-- 2. Hapus baris tersebut
DELETE FROM ac_inventory_stock_movement
WHERE ism_type = 'initial'
  AND ism_quantity = 0
  AND ism_stock_before = 0
  AND ism_stock_after = 0
  AND ism_note = 'Stok awal';

-- 3. Verifikasi: seharusnya 0 baris
SELECT COUNT(*) AS sisa_stok_awal_nol
FROM ac_inventory_stock_movement
WHERE ism_type = 'initial' AND ism_quantity = 0;
