package utils

// AdminCoinMessageSelect reads the actual message sent to the customer,
// linked by the topup ID rather than by amount or timestamp alone.
// The caller must alias ac_top_koin as t.
const AdminCoinMessageSelect = `(SELECT n.nm_pesan FROM ac_notif_master n
 WHERE n.nm_created >= t.tk_created AND n.nm_created <= DATE_ADD(t.tk_created, INTERVAL 1 MINUTE)
 AND JSON_UNQUOTE(JSON_EXTRACT(n.nm_payload, '$.topup_id')) = t.id
 AND n.nm_judul = 'Tambahan Koin Masuk'
 ORDER BY n.nm_created DESC LIMIT 1) AS tk_customer_message`
