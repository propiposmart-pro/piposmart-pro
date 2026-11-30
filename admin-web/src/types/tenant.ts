export interface Tenant {
  ot_id: string;
  ot_nama: string;
  ot_status: number;
  ot_created: string;
  ot_alamat?: string;
  ot_nohp?: string;
  ot_gambar?: string;
  
  // Location Stack
  ot_provinsi?: string;
  ot_kota?: string;
  ot_kecamatan?: string;

  // Operational Context
  ot_tipe_lokasi_usaha?: string;
  ot_modal_usaha?: string;
  ot_jumlah_karyawan?: string;
  ot_jumlah_mesin?: string;
  ot_tanggal_berjalan?: string;

  owner_id: number;
  owner_name: string;
  owner_email: string;
  owner_nohp?: string;
  owner_lead_source?: string;
  /** ACTIVE (paket berlaku), TRIAL, atau EXPIRED. */
  subscription_status: "ACTIVE" | "TRIAL" | "EXPIRED" | string;
  expiry_date: string;
  /** Paket membership terakhir (BASIC/BUSINESS/PRO). */
  plan_code?: string | null;

  // Performance Metrics
  daily_tx_count: number;
  daily_tx_amount: number;
  total_tx_count: number;
  total_tx_amount: number;
  /** Jumlah pembelian membership dari store sepanjang waktu. */
  purchase_count?: number;

  // Keaktifan Nasabah (berbasis transaksi laundry)
  /** Timestamp transaksi laundry terakhir. Null = belum pernah transaksi. */
  last_tx_at?: string | null;
  /** Jumlah nota 7 hari terakhir. */
  tx_count_7d?: number;
  /** Jumlah nota 30 hari terakhir. */
  tx_count_30d?: number;

  // Subscription & Guardrails
  ot_trial_at?: string;
  ot_plan?: string | null;
  ot_plan_expires_at?: string | null;
  ot_max_pegawai_base: number;

  // Feature Flags
  ot_skip_proses: number;
  ot_metode_pembayaran: number;
  ot_fitur_diskon: number;
  ot_timezone: string;
  ot_zona_waktu?: string;
}

export interface OutletNameHistory {
  id: number;
  ot_id: string;
  old_name: string;
  new_name: string;
  changed_by?: string;
  changed_by_type?: string;
  created_at: string;
}
