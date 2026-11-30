import api from "@/lib/api-client";
import { ApiResponse } from "@/types/api";

export interface AnalyticsQuery {
  days?: number;
  startDate?: string;
  endDate?: string;
}

type AnalyticsQueryInput = AnalyticsQuery | number;

const normalizeAnalyticsQuery = (query: AnalyticsQueryInput = { days: 30 }): AnalyticsQuery => {
  if (typeof query === "number") {
    return { days: query };
  }
  return query;
};

const buildAnalyticsQuery = (query: AnalyticsQueryInput = {}) => {
  const normalized = normalizeAnalyticsQuery(query);
  const params = new URLSearchParams();

  if (normalized.startDate || normalized.endDate) {
    const startDate = normalized.startDate || normalized.endDate;
    const endDate = normalized.endDate || normalized.startDate;
    if (startDate) params.set("start_date", startDate);
    if (endDate) params.set("end_date", endDate);
  } else {
    params.set("days", String(normalized.days ?? 30));
  }

  return params.toString();
};

/** Jumlah pembelian membership dari store per hari (bukan rupiah: harga ada di store). */
export interface RevenuePoint {
  date: string;
  basic: number;
  business: number;
  pro: number;
  total: number;
}

export interface RevenueSummary {
  total_purchases: number;
  basic_purchases: number;
  business_purchases: number;
  pro_purchases: number;
  avg_daily_purchases: number;
  series: RevenuePoint[];
  // Retensi all-time: outlet pembeli dibagi sekali beli vs perpanjang (>=2x).
  paid_outlets?: number;
  new_paid_outlets?: number;
  repeat_paid_outlets?: number;
  repeat_rate?: number;
}

export interface GrowthPoint {
  date: string;
  new_owners: number;
  new_outlets: number;
}

export interface GrowthSummary {
  total_new_owners: number;
  total_new_outlets: number;
  recent_new_owners: number; // 3 hari terakhir
  trial_outlets: number;
  pro_outlets: number;
  expired_outlets: number;
  conversion_rate: number;
  series: GrowthPoint[];
}

export interface GeoPoint {
  name: string;
  count: number;
  percentage: number;
}

export interface GeoSummary {
  top_provinsi: GeoPoint[];
  top_kota: GeoPoint[];
  total_outlets: number;
}

export interface ActivityPoint {
  date: string;
  active_outlets: number;
  total_orders: number;
  gmv: number;
}

export interface ActivitySummary {
  today_active_outlets: number;
  today_orders: number;
  today_gmv: number;
  total_workforce: number;
  total_customers: number;
  avg_orders_per_outlet: number;
  series: ActivityPoint[];
}

export interface InactiveOwner {
  id: string;
  name: string;
  email: string;
  total_outlets: number;
  last_transaction_date: string | null;
}

export interface InactiveOwnerSummary {
  days: number;
  total: number;
  owners: InactiveOwner[];
}

export const analyticsService = {
  getRevenue: async (query: AnalyticsQueryInput = { days: 30 }) => {
    const res = await api.get<ApiResponse<RevenueSummary>>(`/analytics/revenue?${buildAnalyticsQuery(query)}`);
    return res.data.data;
  },
  getGrowth: async (query: AnalyticsQueryInput = { days: 30 }) => {
    const res = await api.get<ApiResponse<GrowthSummary>>(`/analytics/growth?${buildAnalyticsQuery(query)}`);
    return res.data.data;
  },
  getGeography: async (query: AnalyticsQueryInput = { days: 30 }) => {
    const res = await api.get<ApiResponse<GeoSummary>>(`/analytics/geography?${buildAnalyticsQuery(query)}`);
    return res.data.data;
  },
  getActivity: async (query: AnalyticsQueryInput = { days: 30 }) => {
    const res = await api.get<ApiResponse<ActivitySummary>>(`/analytics/activity?${buildAnalyticsQuery(query)}`);
    return res.data.data;
  },
  getInactiveOwners: async (query: AnalyticsQueryInput = { days: 30 }) => {
    const res = await api.get<ApiResponse<InactiveOwnerSummary>>(`/analytics/inactive-owners?${buildAnalyticsQuery(query)}`);
    return res.data.data;
  },
};
