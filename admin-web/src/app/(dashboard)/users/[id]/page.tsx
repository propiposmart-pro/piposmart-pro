"use client";

import { useCallback, useEffect, useState } from "react";
import { useParams, useRouter } from "next/navigation";
import Link from "next/link";
import {
  ArrowLeft,
  Mail,
  Activity,
  Users,
  ArrowUpRight,
  ShieldAlert,
  Receipt,
  Store,
  GitBranch,
  Layers,
  Target,
  ArrowDownRight,
  ExternalLink,
  MessageCircle,
} from "lucide-react";
import { userService } from "@/services/user.service";
import { Card } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { Tabs, TabsContent, TabsTrigger } from "@/components/ui/tabs";
import { ScrollableTabsList } from "@/components/ui/scrollable-tabs-list";
import { format } from "date-fns";
import { id as localeId } from "date-fns/locale";
import { cn } from "@/lib/utils";
import { ExportExcelButton } from "@/components/shared/export-excel-button";
import { toast } from "sonner";
import PermissionGate from "@/components/shared/permission-gate";
import { DeviceActivity } from "@/components/modules/device-activity";

// ── Compact KPI ────────────────────────────────────────────────────────────────
function Kpi({ label, value }: { label: string; value: string | number }) {
  return (
    <div className="flex-1 p-4 bg-white border border-slate-200 rounded-lg">
      <p className="text-[9px] font-bold uppercase tracking-widest text-slate-400 mb-1">{label}</p>
      <p className="text-lg font-extrabold text-slate-900 tracking-tight">{value}</p>
    </div>
  );
}

// ── Empty state ────────────────────────────────────────────────────────────────
function Empty({ icon: Icon, text }: { icon: React.ElementType; text: string }) {
  return (
    <div className="py-16 text-center">
      <Icon className="h-7 w-7 text-slate-200 mx-auto mb-2" />
      <p className="text-[10px] font-bold text-slate-400 uppercase tracking-widest">{text}</p>
    </div>
  );
}

// ── Section header ─────────────────────────────────────────────────────────────
function SectionHeader({ label, action }: { label: string; action?: React.ReactNode }) {
  return (
    <div className="px-5 py-3 border-b border-slate-100 bg-slate-50/50 flex items-center justify-between">
      <p className="text-[10px] font-bold uppercase tracking-widest text-slate-400">{label}</p>
      {action}
    </div>
  );
}

interface OwnerProfileDetail {
  name: string;
  email: string;
  nohp?: string;
  status: number;
  created_at: string;
  lead_source?: string;
}

interface OwnerStatsDetail {
  membership_purchases: number;
  total_customers: number;
}

interface OwnerOutletDetailRow {
  id: string;
  name: string;
  plan_code?: string | null;
  plan_expires_at?: string | null;
  trial_expires_at?: string | null;
  total_trx: number;
  total_revenue: number;
}

interface OwnerMembershipRow {
  sp_id: number;
  sp_outlet: string;
  outlet_nama: string;
  sp_plan: string;
  sp_duration_months: number;
  sp_store: string;
  sp_period_start: string;
  sp_period_end: string;
  sp_actor: string;
  sp_created: string;
}

interface OwnerDetailData {
  profile: OwnerProfileDetail;
  stats: OwnerStatsDetail;
  outlets: OwnerOutletDetailRow[];
  membership_history: OwnerMembershipRow[];
}

function normalizeWhatsapp(phone?: string | null) {
  if (!phone) return null;
  const digits = String(phone).replace(/\D/g, "");
  if (!digits) return null;
  if (digits.startsWith("62")) return `https://wa.me/${digits}`;
  if (digits.startsWith("0")) return `https://wa.me/62${digits.slice(1)}`;
  return `https://wa.me/${digits}`;
}

export default function UserDetailPage() {
  const params = useParams();
  const router = useRouter();
  const [loading, setLoading] = useState(true);
  const [data, setData] = useState<OwnerDetailData | null>(null);

  const fetchDetail = useCallback(async () => {
    try {
      const res = await userService.getOwnerDetail(params.id as string);
      if (res.status) setData(res.data as OwnerDetailData);
    } catch {
      toast.error("Gagal memuat detail owner");
    } finally {
      setLoading(false);
    }
  }, [params.id]);

  useEffect(() => {
    fetchDetail();
  }, [fetchDetail]);

  if (loading)
    return (
      <div className="flex items-center justify-center min-h-[400px] gap-3">
        <Activity className="h-5 w-5 text-primary animate-spin" />
        <p className="text-[10px] font-bold text-slate-400 uppercase tracking-widest">Memuat...</p>
      </div>
    );

  if (!data)
    return (
      <div className="flex flex-col items-center justify-center min-h-[400px] gap-3">
        <ShieldAlert className="h-8 w-8 text-rose-500" />
        <p className="text-sm font-bold text-slate-900">Owner tidak ditemukan</p>
        <Button variant="ghost" onClick={() => router.back()} size="sm">Kembali</Button>
      </div>
    );

  const { profile, stats, outlets = [], membership_history = [] } = data;
  const waHref = normalizeWhatsapp(profile.nohp);

  return (
    <PermissionGate module="users" action="read">
      <div className="space-y-5 pb-16">

      {/* ── HEADER ────────────────────────────────────────────────────────── */}
      <div className="flex items-center gap-3">
        <Button
          variant="ghost" size="icon"
          onClick={() => router.back()}
          className="h-8 w-8 rounded text-slate-500 border border-slate-200 bg-white shrink-0"
        >
          <ArrowLeft className="h-4 w-4" />
        </Button>
        <div className="flex-1 min-w-0">
          <div className="flex items-center gap-2">
            <h1 className="text-lg font-extrabold tracking-tight text-slate-900 truncate">{profile.name}</h1>
            <Badge className={cn(
              "rounded px-2 py-0.5 text-[9px] font-bold uppercase shadow-none border shrink-0",
              profile.status === 1
                ? "bg-emerald-50 text-emerald-600 border-emerald-100"
                : "bg-rose-50 text-rose-600 border-rose-100"
            )}>
              {profile.status === 1 ? "Aktif" : "Suspended"}
            </Badge>
          </div>
          <div className="flex items-center gap-3 mt-0.5 text-[10px] font-medium text-slate-400">
            <span className="flex items-center gap-1"><Mail className="h-3 w-3" />{profile.email}</span>
            <span>·</span>
            <span>Bergabung {format(new Date(profile.created_at), "MMM yyyy", { locale: localeId })}</span>
            <span>·</span>
            <span className="font-mono text-slate-500">#{params.id}</span>
          </div>
        </div>
        <PermissionGate module="users" action="update">
          <Link href={`/users/${params.id}/edit`}>
            <Button
              variant="outline"
              size="sm"
              className="h-8 rounded text-[10px] font-bold uppercase tracking-widest border-slate-200 bg-white text-slate-600 hover:text-primary hover:bg-primary/5"
            >
              Atur Profil
            </Button>
          </Link>
        </PermissionGate>
      </div>

      {/* ── KPI ROW ───────────────────────────────────────────────────────── */}
      <div className="flex gap-3 flex-wrap">
        <Kpi label="Pembelian Membership" value={`${(stats.membership_purchases ?? 0).toLocaleString()}×`} />
        <Kpi label="Total Pelanggan" value={`${(stats.total_customers ?? 0).toLocaleString()}`} />
        <Kpi label="Total Outlet" value={`${outlets.length} Unit`} />
      </div>

      {/* ── MAIN GRID ─────────────────────────────────────────────────────── */}
      <div className="grid grid-cols-1 lg:grid-cols-[minmax(0,1fr)_280px] gap-5">

        {/* LEFT: Tabs */}
        <div className="min-w-0">
          <Tabs defaultValue="portfolio" className="min-w-0 w-full">
            <ScrollableTabsList aria-label="Navigasi detail owner" className="mb-4">
              {[
                { value: "portfolio", icon: Layers, label: "Portfolio" },
                { value: "membership", icon: Receipt, label: "Membership" },
                { value: "devices", icon: Users, label: "Perangkat & Aktivitas" },
              ].map(({ value, icon: Icon, label }) => (
                <TabsTrigger
                  key={value} value={value}
                  className="h-8 flex-none rounded px-4 font-bold text-[10px] uppercase gap-1.5 data-[state=active]:bg-primary/10 data-[state=active]:text-primary data-[state=active]:shadow-none"
                >
                  <Icon className="h-3 w-3" />{label}
                </TabsTrigger>
              ))}
            </ScrollableTabsList>

            {/* TAB: PORTFOLIO */}
            <TabsContent value="devices"><DeviceActivity endpoint={`/users/${params.id}/devices`} /></TabsContent>
            <TabsContent value="portfolio">
              <Card className="border border-slate-200 shadow-none bg-white overflow-hidden p-0 rounded-lg">
                <SectionHeader
                  label={`Owner Portfolio — ${outlets.length} Outlet`}
                />
                <div className="hidden overflow-x-auto md:block">
                  <table className="w-full text-left border-collapse">
                    <thead>
                      <tr className="bg-slate-50/50 border-b border-slate-100">
                        <th className="px-5 py-3 text-[9px] font-bold uppercase text-slate-400 tracking-wider">Outlet</th>
                        <th className="px-5 py-3 text-[9px] font-bold uppercase text-slate-400 tracking-wider text-center">Paket</th>
                        <th className="px-5 py-3 text-[9px] font-bold uppercase text-slate-400 tracking-wider text-center">Orders</th>
                        <th className="px-5 py-3 text-[9px] font-bold uppercase text-slate-400 tracking-wider text-right">Revenue</th>
                        <th className="px-5 py-3 text-[9px] font-bold uppercase text-slate-400 tracking-wider text-right">Aksi</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-slate-100">
                      {outlets.length === 0 ? (
                        <tr><td colSpan={5}><Empty icon={Store} text="Belum ada outlet terdaftar" /></td></tr>
                      ) : outlets.map((outlet) => (
                        <tr key={outlet.id} className="hover:bg-slate-50/30 transition-colors">
                          <td className="px-5 py-3">
                            <Link href={`/tenants/${outlet.id}`} className="font-bold text-slate-900 text-xs hover:text-primary hover:underline transition-colors">
                              {outlet.name}
                            </Link>
                            <p className="text-[9px] font-mono text-slate-400 mt-0.5">#{outlet.id}</p>
                          </td>
                          <td className="px-5 py-3 text-center font-bold text-slate-700 text-xs tabular-nums">
                            {outlet.plan_code ?? "—"}
                          </td>
                          <td className="px-5 py-3 text-center font-bold text-slate-700 text-xs tabular-nums">
                            {outlet.total_trx.toLocaleString()}
                          </td>
                          <td className="px-5 py-3 text-right font-bold text-primary text-xs tabular-nums">
                            Rp {outlet.total_revenue.toLocaleString()}
                          </td>
                          <td className="px-5 py-3 text-right">
                            <Link href={`/tenants/${outlet.id}`}>
                              <Button variant="ghost" size="sm" className="h-7 px-2 text-[9px] font-bold uppercase text-primary hover:bg-primary/5 gap-1">
                                Detail <ExternalLink className="h-3 w-3" />
                              </Button>
                            </Link>
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
                <div className="space-y-3 p-4 md:hidden">
                  {outlets.length === 0 ? (
                    <Empty icon={Store} text="Belum ada outlet terdaftar" />
                  ) : outlets.map((outlet) => (
                    <div key={outlet.id} className="rounded-xl border border-slate-100 bg-slate-50/60 p-4">
                      <div className="space-y-3">
                        <div>
                          <Link href={`/tenants/${outlet.id}`} className="text-sm font-bold text-slate-900 hover:text-primary hover:underline">
                            {outlet.name}
                          </Link>
                          <p className="mt-1 text-[10px] font-mono text-slate-400">#{outlet.id}</p>
                        </div>
                        <div className="grid grid-cols-2 gap-3">
                          <div className="rounded-lg border border-slate-100 bg-white p-3">
                            <p className="text-[9px] font-bold uppercase text-slate-400">Paket</p>
                            <p className="mt-1 text-sm font-black text-slate-900">{outlet.plan_code ?? "—"}</p>
                          </div>
                          <div className="rounded-lg border border-slate-100 bg-white p-3">
                            <p className="text-[9px] font-bold uppercase text-slate-400">Orders</p>
                            <p className="mt-1 text-sm font-black text-slate-900">{outlet.total_trx.toLocaleString()}</p>
                          </div>
                        </div>
                        <div className="rounded-lg border border-slate-100 bg-white p-3">
                          <p className="text-[9px] font-bold uppercase text-slate-400">Revenue</p>
                          <p className="mt-1 text-sm font-black text-primary">Rp {outlet.total_revenue.toLocaleString()}</p>
                        </div>
                      </div>
                    </div>
                  ))}
                </div>
              </Card>
            </TabsContent>

            {/* TAB: MEMBERSHIP */}
            <TabsContent value="membership">
              <Card className="border border-slate-200 shadow-none bg-white overflow-hidden rounded-lg p-0">
                <SectionHeader label={`Riwayat Membership — ${membership_history.length}`} />
                {membership_history.length === 0 ? (
                  <Empty icon={Receipt} text="Belum ada pembelian membership" />
                ) : (
                  <div className="overflow-x-auto">
                    <table className="w-full text-left border-collapse">
                      <thead>
                        <tr className="bg-slate-50/50 border-b border-slate-100">
                          <th className="px-5 py-3 text-[9px] font-bold uppercase text-slate-400 tracking-wider">Outlet</th>
                          <th className="px-5 py-3 text-[9px] font-bold uppercase text-slate-400 tracking-wider">Paket</th>
                          <th className="px-5 py-3 text-[9px] font-bold uppercase text-slate-400 tracking-wider">Periode</th>
                          <th className="px-5 py-3 text-[9px] font-bold uppercase text-slate-400 tracking-wider">Sumber</th>
                        </tr>
                      </thead>
                      <tbody className="divide-y divide-slate-100">
                        {membership_history.map((m) => (
                          <tr key={m.sp_id}>
                            <td className="px-5 py-3 text-xs font-bold text-slate-900">{m.outlet_nama}</td>
                            <td className="px-5 py-3 text-xs">{m.sp_plan} · {m.sp_duration_months} bln</td>
                            <td className="px-5 py-3 text-xs whitespace-nowrap">
                              {format(new Date(m.sp_period_start), "dd MMM yyyy", { locale: localeId })} – {format(new Date(m.sp_period_end), "dd MMM yyyy", { locale: localeId })}
                            </td>
                            <td className="px-5 py-3 text-[10px] text-slate-500">{m.sp_store.replaceAll("_", " ")}</td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                )}
              </Card>
            </TabsContent>
          </Tabs>
        </div>

        {/* SIDEBAR */}
        <div className="space-y-4">
          <Card className="border border-slate-200 shadow-none bg-white overflow-hidden rounded-lg p-0">
            <SectionHeader label="Info Akun" />
            <table className="w-full text-left border-collapse">
              <tbody className="divide-y divide-slate-100">
                {[
                  { label: "ID Owner", value: `#${params.id}`, mono: true },
                  { label: "Status", value: profile.status === 1 ? "Aktif" : "Suspended" },
                  { label: "Sumber Informasi", value: profile.lead_source || "—" },
                  { label: "Telepon", value: profile.nohp || "—" },
                  { label: "Bergabung", value: format(new Date(profile.created_at), "dd MMM yyyy", { locale: localeId }) },
                ].map(({ label, value, mono }) => (
                  <tr key={label}>
                    <td className="px-4 py-3 text-[9px] font-bold uppercase text-slate-400 tracking-wider w-28">{label}</td>
                    <td className={cn("px-4 py-3 text-xs font-bold text-slate-900", mono && "font-mono text-slate-600")}>{value}</td>
                  </tr>
                ))}
              </tbody>
            </table>
            {waHref && (
              <div className="p-4 border-t border-slate-100">
                <a href={waHref} target="_blank" rel="noreferrer">
                  <Button className="w-full h-9 text-[10px] font-bold uppercase gap-2 bg-emerald-600 hover:bg-emerald-700 text-white rounded shadow-none">
                    <MessageCircle className="h-3.5 w-3.5" />
                    WhatsApp Owner
                  </Button>
                </a>
              </div>
            )}
          </Card>
        </div>
      </div>
      </div>
    </PermissionGate>
  );
}
