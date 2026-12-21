-- Tambahkan permission laporan "read_sales_summary" (Ringkasan Penjualan)
-- untuk role existing yang sudah punya akses penjualan (read_omset).
-- Dengan ini role lama tidak kehilangan akses halaman Ringkasan Penjualan.

UPDATE ac_role
SET rl_permission = JSON_ARRAY_APPEND(
    rl_permission,
    '$.laporan',
    'read_sales_summary'
)
WHERE JSON_VALID(rl_permission)
  AND JSON_CONTAINS_PATH(rl_permission, 'one', '$.laporan')
  AND JSON_SEARCH(rl_permission, 'one', 'all', NULL, '$.laporan[*]') IS NULL
  AND JSON_SEARCH(rl_permission, 'one', 'read_sales_summary', NULL, '$.laporan[*]') IS NULL
  AND JSON_SEARCH(rl_permission, 'one', 'read_omset', NULL, '$.laporan[*]') IS NOT NULL;
