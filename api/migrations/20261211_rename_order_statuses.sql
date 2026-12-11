-- Rename persisted order statuses to the Piposmart PRO terminology.
-- Run once against the application database before deploying the new API.
UPDATE ac_transaksi SET tr_status_order = 'Diterima' WHERE tr_status_order = 'Antrian';
UPDATE ac_transaksi SET tr_status_order = 'Diproses' WHERE tr_status_order = 'Proses';
UPDATE ac_transaksi SET tr_status_order = 'Siap Diambil' WHERE tr_status_order = 'Siap Ambil';

UPDATE ac_log_transaksi SET lr_old_value = 'Diterima'
WHERE lr_field = 'status_order' AND lr_old_value = 'Antrian';
UPDATE ac_log_transaksi SET lr_new_value = 'Diterima'
WHERE lr_field = 'status_order' AND lr_new_value = 'Antrian';
UPDATE ac_log_transaksi SET lr_old_value = 'Diproses'
WHERE lr_field = 'status_order' AND lr_old_value = 'Proses';
UPDATE ac_log_transaksi SET lr_new_value = 'Diproses'
WHERE lr_field = 'status_order' AND lr_new_value = 'Proses';
UPDATE ac_log_transaksi SET lr_old_value = 'Siap Diambil'
WHERE lr_field = 'status_order' AND lr_old_value = 'Siap Ambil';
UPDATE ac_log_transaksi SET lr_new_value = 'Siap Diambil'
WHERE lr_field = 'status_order' AND lr_new_value = 'Siap Ambil';
