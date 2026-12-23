import api from "@/lib/api-client";
import { ApiResponse } from "@/types/api";

export interface BankAccount {
  id: number;
  bank: string;
  number: string;
  name: string;
  is_active: boolean;
  sort_order: number;
}

export interface BankAccountInput {
  bank: string;
  number: string;
  name: string;
  is_active?: boolean;
  sort_order?: number;
}

export interface TopupPackage {
  id: string;
  amount: number;
  bonus: number;
  ios_product_id: string;
  is_active: boolean;
  sort_order: number;
}

export interface TopupPackageInput {
  id?: string;
  amount?: number;
  bonus?: number;
  ios_product_id?: string;
  is_active?: boolean;
  sort_order?: number;
}

export interface WalletRow {
  owner_id: number;
  owner_nama: string;
  owner_email: string;
  balance: number;
  outlet_count: number;
  updated_at: string | null;
}

export type WalletEntryType = "TOPUP" | "BONUS" | "PURCHASE" | "ADJUST" | "REFUND";

export interface RevenueChannel {
  channel: "DUITKU" | "MANUAL" | "APP_STORE";
  label: string;
  count: number;
  amount: number;
  membership: number;
  topup: number;
  estimated: boolean;
}

export interface RevenueReport {
  start: string;
  end: string;
  channels: RevenueChannel[];
  cash_total: number;
  estimated_app_store: number;
  wallet_spent_count: number;
  wallet_spent: number;
  refunds: number;
  wallet_outstanding: number;
}

export interface WalletEntry {
  id: number;
  owner_user_id: number;
  type: WalletEntryType;
  amount: number;
  balance_after: number;
  ref: string;
  outlet_id?: string;
  note?: string;
  actor: string;
  created_at: string;
}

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
  price_idr?: number;
  compare_price_idr?: number;
  badge?: "" | "RECOMMENDED" | "BEST_SELLER";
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

export type PaymentOrderStatus =
  | "PENDING"
  | "WAITING_REVIEW"
  | "PAID"
  | "REJECTED"
  | "EXPIRED"
  | "CANCELLED";

export interface PaymentOrderRow {
  id: string;
  outlet_id: string;
  outlet_nama: string;
  owner_user_id: number;
  product_id: string;
  kind?: "MEMBERSHIP" | "TOPUP";
  plan_code: string;
  duration_months: number;
  base_amount: number;
  bonus?: number;
  unique_code: number;
  amount: number;
  method: "DUITKU" | "MANUAL";
  status: PaymentOrderStatus;
  proof_url?: string;
  proof_note?: string;
  reject_reason?: string;
  reviewed_by?: string;
  expires_at: string;
  paid_at?: string | null;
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
  updateProduct: async (
    productId: string,
    patch: Partial<Pick<PlanProduct, "price_idr" | "compare_price_idr" | "badge">>,
  ) => {
    const res = await api.patch<ApiResponse<null>>(
      `/subscriptions/products/${encodeURIComponent(productId)}`,
      patch,
    );
    return res.data;
  },
  revenue: async (start: string, end: string) => {
    const q = new URLSearchParams({ start, end }).toString();
    const res = await api.get<ApiResponse<RevenueReport>>(`/subscriptions/revenue?${q}`);
    return res.data.data;
  },
  listOrders: async (query: string) => {
    const res = await api.get<
      ApiResponse<{ data: PaymentOrderRow[]; total: number; page: number; limit: number }>
    >(`/subscriptions/orders?${query}`);
    return res.data.data;
  },
  approveOrder: async (id: string) => {
    const res = await api.post<ApiResponse<PaymentOrderRow>>(
      `/subscriptions/orders/${encodeURIComponent(id)}/approve`,
    );
    return res.data;
  },
  rejectOrder: async (id: string, reason: string) => {
    const res = await api.post<ApiResponse<PaymentOrderRow>>(
      `/subscriptions/orders/${encodeURIComponent(id)}/reject`,
      { reason },
    );
    return res.data;
  },
  listTopupPackages: async () => {
    const res = await api.get<ApiResponse<TopupPackage[]>>("/subscriptions/topup-packages");
    return res.data;
  },
  createTopupPackage: async (input: TopupPackageInput) => {
    const res = await api.post<ApiResponse<TopupPackage>>("/subscriptions/topup-packages", input);
    return res.data;
  },
  updateTopupPackage: async (id: string, input: TopupPackageInput) => {
    const res = await api.put<ApiResponse<TopupPackage>>(
      `/subscriptions/topup-packages/${encodeURIComponent(id)}`,
      input,
    );
    return res.data;
  },
  listWallets: async (params: { search?: string; page?: number; limit?: number }) => {
    const res = await api.get<ApiResponse<{ data: WalletRow[]; total: number; page: number; limit: number }>>(
      "/subscriptions/wallets",
      { params },
    );
    return res.data;
  },
  walletEntries: async (ownerId: number, page = 1) => {
    const res = await api.get<
      ApiResponse<{ data: WalletEntry[]; total: number; page: number; limit: number; balance: number }>
    >(`/subscriptions/wallets/${ownerId}/entries`, { params: { page, limit: 30 } });
    return res.data;
  },
  adjustWallet: async (ownerId: number, amount: number, note: string) => {
    const res = await api.post<ApiResponse<WalletEntry>>(`/subscriptions/wallets/${ownerId}/adjust`, {
      amount,
      note,
    });
    return res.data;
  },
  listBankAccounts: async () => {
    const res = await api.get<ApiResponse<BankAccount[]>>("/subscriptions/bank-accounts");
    return res.data;
  },
  createBankAccount: async (input: BankAccountInput) => {
    const res = await api.post<ApiResponse<BankAccount>>("/subscriptions/bank-accounts", input);
    return res.data;
  },
  updateBankAccount: async (id: number, input: BankAccountInput) => {
    const res = await api.put<ApiResponse<BankAccount>>(`/subscriptions/bank-accounts/${id}`, input);
    return res.data;
  },
  deleteBankAccount: async (id: number) => {
    const res = await api.delete<ApiResponse<null>>(`/subscriptions/bank-accounts/${id}`);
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
