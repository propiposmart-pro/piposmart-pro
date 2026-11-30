export interface Customer {
  id?: string | number;
  name?: string;
  nohp?: string;
  outlet_name?: string;
  outlet_id?: string;
  total_transaksi?: number;
  total_spent?: number;
  created_at?: string;
}

export interface Owner {
  id: string | number;
  name: string;
  email: string;
  nohp?: string;
  owner_code?: string;
  created_at?: string;
  total_outlets?: number;
}

export interface EconomyConfig {
  cfg_key: string;
  cfg_value: string;
  cfg_type?: string;
  cfg_desc?: string;
}

export interface OwnerOutlet {
  ot_id: string;
  ot_nama: string;
  ot_kota?: string;
  ot_koin?: number;
  ot_status?: number;
}

export interface OwnerDetail {
  profile: Owner;
  outlets: OwnerOutlet[];
}

export interface Addon {
  ad_id: string;
  ad_nama: string;
  ad_link: string;
  ad_harga: number;
  ad_keterangan: string;
  ad_status: number;
  ad_created?: string;
}

export interface OtpLog {
  id: number;
  phone: string;
  email?: string | null;
  flow: string;
  event: string;
  provider: string;
  otp_code?: string | null;
  message: string;
  created_at: string;
}

export interface AccountDeletion {
  id: number;
  actor_id: string;
  actor_type: "user" | "admin" | string;
  actor_name?: string | null;
  actor_email?: string | null;
  actor_phone?: string | null;
  reason: string;
  reason_detail?: string | null;
  snapshot?: Record<string, unknown> | null;
  created_at: string;
}
