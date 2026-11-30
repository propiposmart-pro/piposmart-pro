-- Register Inventory as a purchasable add-on.
-- Existing inventory data is retained; access is controlled by the active
-- entitlement associated with this catalog entry.
INSERT INTO ac_addons (
  ad_id,
  ad_addons,
  ad_link,
  ad_harga,
  ad_keterangan,
  ad_status,
  ad_created
)
VALUES (
  'AD-010',
  'Inventory',
  'INVENTORY',
  30,
  'Kelola stok, riwayat pergerakan, stock opname, dan analitik inventory.',
  1,
  NOW()
)
ON DUPLICATE KEY UPDATE
  ad_addons = VALUES(ad_addons),
  ad_link = VALUES(ad_link),
  ad_keterangan = VALUES(ad_keterangan),
  ad_status = 1;
