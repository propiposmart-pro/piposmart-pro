"use client";

import { useCallback } from "react";
import { membershipService, type SubscriberPage } from "@/services/membership.service";
import { useAuthStore } from "@/store/use-auth-store";


import {
  Store, Activity, ArrowRight, RefreshCw,
  LayoutGrid, AlertCircle, UserPlus, TrendingUp, Clock,
  Users, Info, ShieldCheck,
} from "lucide-react";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { ApiResponse } from "@/types/api";
import { Owner } from "@/types/domain";
import useSWR from "swr";
import { apiFetcher } from "@/lib/fetcher";
import Link from "next/link";
import { cn } from "@/lib/utils";
import { format } from "date-fns";
import { id as localeId } from "date-fns/locale";
import { analyticsService, GrowthSummary, ActivitySummary } from "@/services/analytics.service";
import { Badge } from "@/components/ui/badge";
import {
  Tooltip,
  TooltipContent,
  TooltipProvider,
  TooltipTrigger,
} from "@/components/ui/tooltip";

// ─── Tipe data summary platform ───────────────────────────
interface DashboardSummary {
  total_outlets: number;
  new_users_today?: number;
  transactions_today?: number;
  active_tenant: number;
  active_outlets?: number;
  inactive_outlets?: number;
  trial_outlets?: number;
  paid_outlets?: number;
  expired_outlets?: number;
  basic_outlets?: number;
  business_outlets?: number;
  pro_outlets?: number;
  expiring_outlets_7d?: number;
  purchases_today?: number;
  purchases_30d?: number;
  // Status Keaktifan Nasabah (outlet) — berbasis transaksi laundry terakhir
  nasabah_aktif_7d?: number;
  nasabah_aktif_30d?: number;
  nasabah_pasif?: number;
  nasabah_dorman?: number;
  nasabah_belum_transaksi?: number;
}

// ─── Recent Owner Card ─────────────────────────────────────
function RecentOwnerRow({ owner }: { owner: Owner }) {
  const displayName = owner.name || "—";
  return (
    <div className="flex items-center justify-between py-2.5 border-b border-slate-50 last:border-0">
      <div className="flex items-center gap-2.5">
        <div className="h-7 w-7 rounded-full bg-primary/10 text-primary text-[10px] font-extrabold flex items-center justify-center">
          {displayName.charAt(0).toUpperCase()}
        </div>
        <div>
          <p className="text-xs font-bold text-slate-800">{displayName}</p>
          <p className="text-[9px] text-slate-400">{owner.email}</p>
        </div>
      </div>
      <div className="text-right">
        <p className="text-[10px] font-bold text-slate-500">
          {owner.created_at
            ? format(new Date(owner.created_at), "dd MMM, HH:mm", { locale: localeId })
            : "—"}
        </p>
        <p className="text-[9px] text-slate-400">{owner.total_outlets ?? 0} outlet</p>
      </div>
    </div>
  );
}

// ─── KPI Card (gaya analytics) ────────────────────────────
function KpiCard({
  label, value, sub, icon: Icon, color, href,
}: {
  label: string; value: string | number; sub?: string;
  icon: React.ElementType; color: string; href?: string;
}) {
  const card = (
    <Card className="relative overflow-hidden border border-slate-200/60 bg-white/80 backdrop-blur-xl rounded-2xl p-5 flex flex-col gap-3 shadow-sm hover:shadow-xl hover:-translate-y-0.5 transition-all duration-300 group">
      <div className="absolute -top-4 -right-4 p-4 opacity-[0.03] group-hover:scale-150 group-hover:rotate-12 transition-all duration-700 pointer-events-none">
         <Icon className="w-32 h-32" />
      </div>
      <div className={`relative z-10 h-10 w-10 rounded-xl flex items-center justify-center shadow-inner group-hover:-translate-y-1 transition-transform duration-300 ${color}`}>
        <Icon className="h-5 w-5 drop-shadow-sm" />
      </div>
      <div className="relative z-10 mt-1">
        <p className="text-2xl font-extrabold text-slate-900 tracking-tight drop-shadow-sm">{value}</p>
        <p className="text-[10px] font-bold uppercase tracking-widest text-slate-400 mt-1">{label}</p>
        {sub && <p className="text-[10px] text-slate-500 mt-1.5 line-clamp-1">{sub}</p>}
      </div>
    </Card>
  );

  if (!href) return card;

  return (
    <Link href={href} className="block">
      {card}
    </Link>
  );
}

// ─── Main Page ─────────────────────────────────────────────
export default function DashboardPage() {
  const { hasPermission, _hasHydrated } = useAuthStore();
  const canReadAnalytics = _hasHydrated && hasPermission("analytics", "read");
  const canReadUsers = _hasHydrated && hasPermission("users", "read");
  const canReadMemberships = _hasHydrated && hasPermission("subscriptions", "read");

  const { data, error, isLoading, mutate } = useSWR<ApiResponse<DashboardSummary>>(
    "/summary", apiFetcher, {
      dedupingInterval: 60_000, keepPreviousData: true, revalidateOnFocus: false,
    }
  );

  const { data: expiring, isLoading: isExpiringLoading, mutate: mutateExpiring } = useSWR<SubscriberPage>(
    canReadMemberships ? "dashboard-expiring" : null,
    () => membershipService.listSubscribers("status=EXPIRING&limit=10"),
    { dedupingInterval: 60_000 }
  );

  // Recent registrations (3 hari) — pakai endpoint growth dari analytics
  const { data: growth, mutate: mutateGrowth } = useSWR<GrowthSummary>(
    canReadAnalytics ? "dashboard-growth-3" : null, () => analyticsService.getGrowth(3), { dedupingInterval: 120_000 }
  );

  // Today's Activity Summary (GMV)
  const { data: activitySummary, mutate: mutateActivitySummary } = useSWR<ActivitySummary>(
    canReadAnalytics ? "dashboard-activity-1" : null, () => analyticsService.getActivity(1), { dedupingInterval: 120_000 }
  );

  // Recent owners (3 hari) dari endpoint users — filter client-side
  const { data: allOwners, mutate: mutateOwners } = useSWR<ApiResponse<Owner[]>>(
    canReadUsers ? "/users" : null, apiFetcher, { dedupingInterval: 120_000 }
  );


  // Filter owner yang daftar dalam 3 hari terakhir
  const threeDaysAgo = new Date();
  threeDaysAgo.setDate(threeDaysAgo.getDate() - 3);
  const recentOwners = (allOwners?.data || []).filter(
    (o) => o.created_at && new Date(o.created_at) >= threeDaysAgo
  ).sort((a, b) => new Date(b.created_at!).getTime() - new Date(a.created_at!).getTime());

  const stats = data?.data || { total_outlets: 0, active_tenant: 0 };
  const dashboardStats = {
    newUsersToday: stats.new_users_today ?? 0,
    transactionsToday: stats.transactions_today ?? 0,
    trialOutlets: stats.trial_outlets ?? 0,
    paidOutlets: stats.paid_outlets ?? 0,
    expiredOutlets: stats.expired_outlets ?? 0,
    basicOutlets: stats.basic_outlets ?? 0,
    businessOutlets: stats.business_outlets ?? 0,
    proOutlets: stats.pro_outlets ?? 0,
    expiring7d: stats.expiring_outlets_7d ?? 0,
    purchasesToday: stats.purchases_today ?? 0,
    purchases30d: stats.purchases_30d ?? 0,
    nasabahAktif7d: stats.nasabah_aktif_7d ?? 0,
    nasabahAktif30d: stats.nasabah_aktif_30d ?? 0,
    nasabahPasif: stats.nasabah_pasif ?? 0,
    nasabahDorman: stats.nasabah_dorman ?? 0,
    nasabahBelumTransaksi: stats.nasabah_belum_transaksi ?? 0,
  };

  const handleRefresh = useCallback(async () => {
    await Promise.all([
      mutate(),
      mutateExpiring(),
      mutateGrowth(),
      mutateActivitySummary(),
      mutateOwners(),
    ]);
  }, [mutate, mutateExpiring, mutateGrowth, mutateActivitySummary, mutateOwners]);

  return (
    <div className="space-y-6">
      {/* ── COMMAND BAR ── */}
      <div className="flex flex-col md:flex-row md:items-center justify-between gap-4">
        <div className="space-y-0.5">
          <h1 className="text-xl font-bold tracking-tight text-slate-900 flex items-center gap-2 font-heading">
            <LayoutGrid className="h-5 w-5 text-primary" />
            Pusat Kontrol
          </h1>
          <p className="text-xs font-medium text-slate-500">
            Ringkasan harian akuisisi, transaksi, dan membership outlet.
          </p>
        </div>
        <div className="flex items-center gap-2">
          {canReadAnalytics && (
            <Link href="/analytics">
              <Button variant="outline" size="sm" className="h-8 px-3 font-bold text-[10px] uppercase tracking-wider gap-2 border-slate-200 text-primary hover:bg-primary/5">
                <TrendingUp className="h-3 w-3" />
                Lihat Analisis
              </Button>
            </Link>
          )}
          <Button
            variant="outline" size="sm"
            onClick={handleRefresh}
            disabled={isLoading}
            className="h-8 px-3 font-bold text-[10px] uppercase tracking-wider gap-2 border-slate-200"
          >
            <RefreshCw className={cn("h-3 w-3", isLoading && "animate-spin")} />
            Segarkan
          </Button>
        </div>
      </div>

      {error && (
        <div className="rounded-lg border border-rose-100 bg-rose-50 px-3 py-2 text-[11px] font-bold text-rose-600 flex items-center gap-2">
          <AlertCircle className="h-4 w-4" />
          {error}
        </div>
      )}

      {/* ── PLATFORM STATS ── */}
      <div className="space-y-4">
        <div className="space-y-1 px-1">
          <p className="text-[10px] font-bold uppercase tracking-[0.24em] text-slate-400">
            Growth Hari Ini
          </p>
          <p className="text-xs text-slate-500">
            Fokus ke akuisisi baru, aktivitas transaksi, dan pembelian membership.
          </p>
        </div>
        <div className="grid grid-cols-1 sm:grid-cols-2 xl:grid-cols-4 gap-4">
          <KpiCard
            label="New User Hari Ini"
            sub="Owner baru yang registrasi hari ini"
            value={isLoading ? "—" : dashboardStats.newUsersToday.toLocaleString("id-ID")}
            icon={UserPlus}
            color="bg-gradient-to-br from-violet-500 to-fuchsia-500 text-white shadow-fuchsia-200"
            href="/users?date_preset=today"
          />
          <KpiCard
            label="Total Transaksi Hari Ini"
            sub="Jumlah transaksi laundry yang tercatat hari ini"
            value={isLoading ? "—" : dashboardStats.transactionsToday.toLocaleString("id-ID")}
            icon={Activity}
            color="bg-gradient-to-br from-sky-500 to-cyan-500 text-white shadow-cyan-200"
            href="/tenants?activity=today_tx"
          />
          <KpiCard
            label="Pembelian Membership Hari Ini"
            sub={`${dashboardStats.purchases30d.toLocaleString("id-ID")} pembelian dalam 30 hari`}
            value={isLoading ? "—" : dashboardStats.purchasesToday.toLocaleString("id-ID")}
            icon={ShieldCheck}
            color="bg-gradient-to-br from-amber-400 to-orange-500 text-white shadow-orange-200"
            href="/memberships"
          />
          <KpiCard
            label="Outlet Operasional Hari Ini"
            sub="Outlet yang benar-benar bertransaksi hari ini"
            value={canReadAnalytics && activitySummary ? activitySummary.today_active_outlets.toLocaleString("id-ID") : "—"}
            icon={TrendingUp}
            color="bg-gradient-to-br from-emerald-400 to-teal-500 text-white shadow-emerald-200"
            href="/tenants?activity=today_tx"
          />
        </div>
      </div>

      {/* ── STATUS MEMBERSHIP ── */}
      <div className="space-y-4">
        <div className="space-y-1 px-1">
          <p className="text-[10px] font-bold uppercase tracking-[0.24em] text-slate-400">
            Status Membership Outlet
          </p>
          <p className="text-xs text-slate-500">
            Paket aktif per outlet. Trial = akses Pro selama masa uji coba.
          </p>
        </div>
        <div className="grid grid-cols-2 gap-3 sm:grid-cols-3 xl:grid-cols-6">
          {[
            { label: "Trial", value: dashboardStats.trialOutlets, href: "/memberships?status=TRIAL", color: "text-sky-700 bg-sky-50 border-sky-200" },
            { label: "Basic", value: dashboardStats.basicOutlets, href: "/memberships?status=ACTIVE&plan=BASIC", color: "text-slate-700 bg-slate-50 border-slate-200" },
            { label: "Business", value: dashboardStats.businessOutlets, href: "/memberships?status=ACTIVE&plan=BUSINESS", color: "text-indigo-700 bg-indigo-50 border-indigo-200" },
            { label: "Pro", value: dashboardStats.proOutlets, href: "/memberships?status=ACTIVE&plan=PRO", color: "text-violet-700 bg-violet-50 border-violet-200" },
            { label: "Habis ≤ 7 hari", value: dashboardStats.expiring7d, href: "/memberships?status=EXPIRING", color: "text-amber-700 bg-amber-50 border-amber-200" },
            { label: "Sudah habis", value: dashboardStats.expiredOutlets, href: "/memberships?status=EXPIRED", color: "text-rose-700 bg-rose-50 border-rose-200" },
          ].map((item) => (
            <Link
              key={item.label}
              href={item.href}
              className={`rounded-2xl border p-4 transition-colors hover:brightness-[0.97] focus:outline-none focus:ring-2 focus:ring-orange-200 ${item.color}`}
            >
              <p className="text-2xl font-extrabold tracking-tight tabular-nums">
                {isLoading ? "—" : item.value.toLocaleString("id-ID")}
              </p>
              <p className="mt-1 text-[10px] font-bold uppercase tracking-widest opacity-80">{item.label}</p>
            </Link>
          ))}
        </div>
      </div>

      {/* ── STATUS KEAKTIFAN NASABAH ── */}
      <div className="space-y-4">
        <div className="space-y-1 px-1">
          <p className="text-[10px] font-bold uppercase tracking-[0.24em] text-slate-400">
            Status Keaktifan Nasabah
          </p>
          <p className="text-xs text-slate-500">
            Klasifikasi outlet berdasarkan transaksi laundry terakhir.
          </p>
        </div>
        <TooltipProvider>
        <div className="grid grid-cols-2 gap-3 sm:grid-cols-3 xl:grid-cols-5">
          {[
            { label: "Aktif (7 hari)", value: dashboardStats.nasabahAktif7d, href: "/tenants?keaktifan=aktif_7d", color: "text-emerald-700 bg-emerald-50 border-emerald-200", explanation: "Outlet yang transaksi laundry terakhirnya terjadi dalam 7 hari terakhir." },
            { label: "Aktif (30 hari)", value: dashboardStats.nasabahAktif30d, href: "/tenants?keaktifan=aktif_30d", color: "text-lime-700 bg-lime-50 border-lime-200", explanation: "Outlet yang terakhir bertransaksi lebih dari 7 hari hingga 30 hari lalu." },
            { label: "Pasif (31-60 hr)", value: dashboardStats.nasabahPasif, href: "/tenants?keaktifan=pasif", color: "text-amber-700 bg-amber-50 border-amber-200", explanation: "Outlet yang transaksi terakhirnya terjadi 31–60 hari lalu dan mulai perlu dihubungi kembali." },
            { label: "Dorman (>60 hr)", value: dashboardStats.nasabahDorman, href: "/tenants?keaktifan=dorman", color: "text-rose-700 bg-rose-50 border-rose-200", explanation: "Outlet yang sudah lebih dari 60 hari tidak mencatat transaksi laundry." },
            { label: "Belum Transaksi", value: dashboardStats.nasabahBelumTransaksi, href: "/tenants?keaktifan=belum", color: "text-slate-600 bg-slate-50 border-slate-200", explanation: "Outlet yang sudah terdaftar tetapi belum pernah mencatat transaksi laundry." },
          ].map((item) => (
            <Tooltip key={item.label}>
              <TooltipTrigger asChild>
                <Link
                  href={item.href}
                  aria-label={`${item.label}. ${item.explanation}`}
                  className={`group relative rounded-2xl border p-4 transition-colors hover:brightness-[0.97] focus:outline-none focus:ring-2 focus:ring-orange-200 ${item.color}`}
                >
                  <Info className="absolute right-3 top-3 h-3.5 w-3.5 opacity-45 transition group-hover:opacity-80" />
                  <p className="text-2xl font-extrabold tracking-tight tabular-nums">
                    {isLoading ? "—" : item.value.toLocaleString("id-ID")}
                  </p>
                  <p className="mt-1 pr-4 text-[10px] font-bold uppercase tracking-widest opacity-80">
                    {item.label}
                  </p>
                </Link>
              </TooltipTrigger>
              <TooltipContent side="top">{item.explanation}</TooltipContent>
            </Tooltip>
          ))}
        </div>
        </TooltipProvider>
      </div>

      {/* ── RECENT REGISTRATIONS + ACTIVITY FEED ── */}
      <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">

        {/* Membership segera habis (2/3 lebar) */}
        <div className="lg:col-span-2 space-y-3">
          <div className="flex items-center justify-between px-1">
            <h3 className="text-[10px] font-bold uppercase tracking-widest text-slate-400 flex items-center gap-2">
              <Clock className="h-3.5 w-3.5" />
              Membership Habis ≤ 7 Hari
            </h3>
            {canReadMemberships && (
              <Link href="/memberships?status=EXPIRING">
                <Button variant="ghost" size="sm" className="text-primary font-bold text-[9px] uppercase tracking-wider h-7">
                  Lihat Semua <ArrowRight className="h-3 w-3 ml-1" />
                </Button>
              </Link>
            )}
          </div>
          <div className="min-h-[300px] rounded-xl border border-slate-200 bg-white overflow-hidden shadow-sm">
            {!canReadMemberships ? (
              <div className="py-16 text-center text-[10px] font-bold uppercase tracking-widest text-slate-400">
                Role ini tidak memiliki akses membership
              </div>
            ) : isExpiringLoading ? (
              <div className="py-16 text-center text-xs text-slate-400">Memuat…</div>
            ) : (expiring?.items ?? []).length === 0 ? (
              <div className="py-16 text-center">
                <ShieldCheck className="h-6 w-6 text-slate-200 mx-auto mb-2" />
                <p className="text-[10px] text-slate-400 font-bold uppercase tracking-widest">
                  Tidak ada membership yang segera habis
                </p>
              </div>
            ) : (
              <div className="divide-y divide-slate-50">
                {(expiring?.items ?? []).map((row) => (
                  <div key={row.outlet_id} className="flex items-center justify-between px-4 py-3">
                    <div>
                      <p className="text-xs font-bold text-slate-800">{row.outlet_nama}</p>
                      <p className="text-[10px] text-slate-400">
                        {row.owner_nama || "—"} · {row.owner_email}
                      </p>
                    </div>
                    <div className="text-right">
                      <p className="text-[10px] font-bold text-slate-600">{row.plan_code ?? "-"}</p>
                      <p className="text-[10px] text-amber-600">
                        {row.plan_expires_at
                          ? format(new Date(row.plan_expires_at), "dd MMM yyyy", { locale: localeId })
                          : "—"}
                      </p>
                    </div>
                  </div>
                ))}
              </div>
            )}
          </div>
        </div>

        {/* Sidebar kanan */}
        <div className="space-y-4">
          {/* Recent New Owners (3 hari) */}
          <Card className="border border-slate-200 rounded-xl bg-white overflow-hidden">
            <div className="px-4 py-3 border-b border-slate-50 flex items-center justify-between bg-slate-50/30">
              <div className="flex items-center gap-2">
                <UserPlus className="h-3.5 w-3.5 text-primary" />
                <p className="text-[10px] font-bold uppercase tracking-widest text-slate-600">
                  Owner Baru (3 Hari)
                </p>
              </div>
              <span className="text-xs font-extrabold text-primary bg-primary/10 px-2 py-0.5 rounded-full">
                {canReadAnalytics ? (growth?.recent_new_owners ?? 0) : 0}
              </span>
            </div>
            <div className="px-4 py-2 max-h-[260px] overflow-y-auto custom-scrollbar">
              {!canReadUsers ? (
                <div className="py-10 text-center">
                  <Users className="h-6 w-6 text-slate-200 mx-auto mb-2" />
                  <p className="text-[10px] text-slate-400 font-bold uppercase tracking-widest">
                    Role ini tidak memiliki akses owner
                  </p>
                </div>
              ) : recentOwners.length === 0 ? (
                <div className="py-10 text-center">
                  <Users className="h-6 w-6 text-slate-200 mx-auto mb-2" />
                  <p className="text-[10px] text-slate-400 font-bold uppercase tracking-widest">
                    Belum ada registrasi baru
                  </p>
                </div>
              ) : (
                recentOwners.slice(0, 8).map((owner) => (
                  <RecentOwnerRow key={owner.id} owner={owner} />
                ))
              )}
            </div>
            {canReadUsers && (
              <div className="px-4 py-2.5 border-t border-slate-50">
                <Link href="/users">
                  <Button variant="ghost" size="sm" className="w-full h-7 text-[10px] font-bold uppercase tracking-wider text-primary hover:bg-primary/5">
                    Lihat Semua Owner <ArrowRight className="h-3 w-3 ml-1" />
                  </Button>
                </Link>
              </div>
            )}
          </Card>

          {/* Quick Links */}
          <Card className="border border-slate-200 rounded-xl bg-white p-4 space-y-2">
            <p className="text-[9px] font-bold uppercase tracking-widest text-slate-400 mb-3">
              Akses Cepat
            </p>
            {[
              { label: "Membership Outlet", href: "/memberships", icon: ShieldCheck },
              { label: "Outlet & Pemilik", href: "/tenants", icon: Store },
              { label: "Analytics Lengkap", href: "/analytics", icon: TrendingUp },
            ].filter(({ href }) => {
              if (href === "/memberships") return canReadMemberships;
              if (href === "/analytics") return canReadAnalytics;
              if (href === "/tenants") return hasPermission("tenants", "read");
              return true;
            }).map(({ label, href, icon: Icon }) => (
              <Link key={href} href={href}>
                <div className="flex items-center justify-between p-2.5 rounded-lg hover:bg-slate-50 transition-colors group cursor-pointer">
                  <div className="flex items-center gap-2.5">
                    <div className="h-7 w-7 rounded-lg bg-slate-100 flex items-center justify-center group-hover:bg-primary/10 group-hover:text-primary transition-colors">
                      <Icon className="h-3.5 w-3.5 text-slate-500 group-hover:text-primary" />
                    </div>
                    <span className="text-xs font-bold text-slate-600 group-hover:text-slate-900">{label}</span>
                  </div>
                  <ArrowRight className="h-3 w-3 text-slate-300 group-hover:text-primary" />
                </div>
              </Link>
            ))}
          </Card>
        </div>
      </div>
    

    </div>
  );
}
