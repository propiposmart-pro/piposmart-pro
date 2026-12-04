import api from "@/lib/api-client";
import { ApiResponse } from "@/types/api";

export type MembershipStatus = "TRIAL" | "ACTIVE" | "EXPIRED";

export interface SubscriberRow {
  outlet_id: string;
  outlet_nama: string;
  owner_id: number;
  owner_nama: string;
  owner_email: string;
  plan_code: string | null;
  plan_expires_at: string | null;
  trial_expires_at: string;
  status: MembershipStatus;
  created_at: string;
}

export interface SubscriberPage {
  items: SubscriberRow[];
  total: number;
  page: number;
  limit: number;
}

export interface PlanProduct {
  product_id: string;
  plan_code: string;
  duration_months: number;
  bonus_months?: number;
  is_active: boolean;
}

export interface Plan {
  code: string;
  nama: string;
  deskripsi: string;
  features: string[] | null;
  max_pegawai: number;
  urutan: number;
  is_active: boolean;
  products?: PlanProduct[];
}

export interface OutletAccess {
  outlet_id: string;
  status: MembershipStatus;
  plan_code: string;
  plan_nama: string;
  features: string[];
  max_pegawai: number;
  expires_at: string | null;
  days_left: number;
  can_transact: boolean;
}

export interface SubscriptionPurchase {
  id: number;
  transaction_id: string;
  outlet_id: string;
  product_id: string;
  plan_code: string;
  duration_months: number;
  store: string;
  period_start: string;
  period_end: string;
  actor: string;
  created_at: string;
}

/** Feature link yang bisa dibuka per paket (sama dengan RequireAddon di API). */
export const FEATURE_OPTIONS: { value: string; label: string }[] = [
  { value: "INVENTORY", label: "Inventory & stok" },
  { value: "ATTENDANCE", label: "Absensi pegawai" },
  { value: "REPORT_DEPOSIT", label: "Laporan deposit" },
  { value: "REPORT_DEBT", label: "Laporan hutang/piutang" },
  { value: "REPORT_CUSTOMER_GROWTH", label: "Laporan pelanggan" },
  { value: "REPORT_SERVICE_SUMMARY", label: "Laporan per layanan" },
  { value: "PAYROLL", label: "Payroll / penggajian" },
  { value: "REPORT_PROFIT_LOSS", label: "Laporan laba-rugi" },
  { value: "KARYAWAN_PERFORMANCE", label: "Performa karyawan" },
];

export const membershipService = {
  listSubscribers: async (query: string) => {
    const res = await api.get<ApiResponse<SubscriberPage>>(
      `/subscriptions/outlets?${query}`,
    );
    return res.data.data;
  },
  outletDetail: async (outletId: string) => {
    const res = await api.get<
      ApiResponse<{ access: OutletAccess; history: SubscriptionPurchase[] }>
    >(`/subscriptions/outlets/${encodeURIComponent(outletId)}`);
    return res.data.data;
  },
  grant: async (body: {
    outlet_id: string;
    plan_code: string;
    months: number;
    note?: string;
  }) => {
    const res = await api.post<ApiResponse<OutletAccess>>(
      "/subscriptions/grant",
      body,
    );
    return res.data;
  },
  plans: async () => {
    const res = await api.get<ApiResponse<Plan[]>>("/subscriptions/plans");
    return res.data.data;
  },
  updatePlan: async (
    code: string,
    body: {
      nama: string;
      deskripsi: string;
      features: string[];
      max_pegawai: number;
      is_active: boolean;
    },
  ) => {
    const res = await api.put<ApiResponse<Plan>>(
      `/subscriptions/plans/${encodeURIComponent(code)}`,
      body,
    );
    return res.data;
  },
  setProductActive: async (productId: string, isActive: boolean) => {
    const res = await api.patch<ApiResponse<null>>(
      `/subscriptions/products/${encodeURIComponent(productId)}`,
      { is_active: isActive },
    );
    return res.data;
  },
};
