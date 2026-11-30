"use client";

import { useCallback, useEffect, useState } from "react";
import { toast } from "sonner";
import { Gift, History, RefreshCw, Search } from "lucide-react";

import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";
import Pagination from "@/components/shared/pagination";
import PermissionGate from "@/components/shared/permission-gate";
import TableSkeleton from "@/components/shared/table-skeleton";
import { useAuthStore } from "@/store/use-auth-store";
import {
  membershipService,
  type MembershipStatus,
  type OutletAccess,
  type SubscriberRow,
  type SubscriptionPurchase,
} from "@/services/membership.service";

const PAGE_SIZE = 20;

const STATUS_STYLE: Record<MembershipStatus, { label: string; className: string }> = {
  ACTIVE: { label: "Aktif", className: "bg-emerald-50 text-emerald-700 border-emerald-200" },
  TRIAL: { label: "Trial", className: "bg-sky-50 text-sky-700 border-sky-200" },
  EXPIRED: { label: "Habis", className: "bg-rose-50 text-rose-700 border-rose-200" },
};

const PLAN_LABEL: Record<string, string> = {
  BASIC: "Basic",
  BUSINESS: "Business",
  PRO: "Pro",
};

function formatDate(value?: string | null) {
  if (!value) return "-";
  const d = new Date(value);
  if (Number.isNaN(d.getTime())) return "-";
  return d.toLocaleDateString("id-ID", { day: "numeric", month: "short", year: "numeric" });
}

function errorMessage(error: unknown, fallback: string) {
  if (typeof error === "object" && error !== null && "response" in error) {
    const msg = (error as { response?: { data?: { message?: string } } }).response?.data?.message;
    if (msg) return msg;
  }
  return fallback;
}

function MembershipsContent() {
  const canGrant = useAuthStore((s) => s.isMaster() || s.hasPermission("subscriptions", "update"));

  const [rows, setRows] = useState<SubscriberRow[]>([]);
  const [total, setTotal] = useState(0);
  const [page, setPage] = useState(1);
  const [status, setStatus] = useState("all");
  const [plan, setPlan] = useState("all");
  const [search, setSearch] = useState("");
  const [query, setQuery] = useState("");
  const [loading, setLoading] = useState(true);

  const [grantTarget, setGrantTarget] = useState<SubscriberRow | null>(null);
  const [detailTarget, setDetailTarget] = useState<SubscriberRow | null>(null);

  // Filter awal dari URL (?status=&plan=&q=), mis. dari dashboard atau detail outlet.
  useEffect(() => {
    const params = new URLSearchParams(window.location.search);
    const st = params.get("status");
    const pl = params.get("plan");
    const q = params.get("q");
    if (st) setStatus(st);
    if (pl) setPlan(pl);
    if (q) {
      setSearch(q);
      setQuery(q);
    }
  }, []);

  const load = useCallback(async () => {
    setLoading(true);
    try {
      const params = new URLSearchParams({ page: String(page), limit: String(PAGE_SIZE) });
      if (status !== "all") params.set("status", status);
      if (plan !== "all") params.set("plan", plan);
      if (query) params.set("q", query);
      const data = await membershipService.listSubscribers(params.toString());
      setRows(data?.items ?? []);
      setTotal(data?.total ?? 0);
    } catch (error) {
      toast.error(errorMessage(error, "Gagal memuat data membership"));
      setRows([]);
    } finally {
      setLoading(false);
    }
  }, [page, status, plan, query]);

  useEffect(() => {
    load();
  }, [load]);

  const totalPages = Math.max(1, Math.ceil(total / PAGE_SIZE));

  return (
    <div className="space-y-6">
      <div className="flex flex-col gap-1">
        <h1 className="text-2xl font-bold text-slate-900">Membership Outlet</h1>
        <p className="text-sm text-slate-500">
          Status langganan per outlet. Pembelian dari app (App Store / Play Store via RevenueCat)
          tercatat otomatis; admin bisa memberi masa aktif manual.
        </p>
      </div>

      <Card className="p-4">
        <form
          className="flex flex-col gap-3 md:flex-row md:items-end"
          onSubmit={(e) => {
            e.preventDefault();
            setPage(1);
            setQuery(search.trim());
          }}
        >
          <div className="flex-1">
            <Label className="text-xs text-slate-500">Cari</Label>
            <div className="relative">
              <Search className="absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-400" />
              <Input
                className="pl-9"
                placeholder="ID / nama outlet, nama atau email owner"
                value={search}
                onChange={(e) => setSearch(e.target.value)}
              />
            </div>
          </div>
          <div className="w-full md:w-44">
            <Label className="text-xs text-slate-500">Status</Label>
            <Select value={status} onValueChange={(v) => { setStatus(v); setPage(1); }}>
              <SelectTrigger><SelectValue /></SelectTrigger>
              <SelectContent>
                <SelectItem value="all">Semua status</SelectItem>
                <SelectItem value="ACTIVE">Aktif</SelectItem>
                <SelectItem value="EXPIRING">Habis ≤ 7 hari</SelectItem>
                <SelectItem value="TRIAL">Trial</SelectItem>
                <SelectItem value="EXPIRED">Habis</SelectItem>
              </SelectContent>
            </Select>
          </div>
          <div className="w-full md:w-40">
            <Label className="text-xs text-slate-500">Paket</Label>
            <Select value={plan} onValueChange={(v) => { setPlan(v); setPage(1); }}>
              <SelectTrigger><SelectValue /></SelectTrigger>
              <SelectContent>
                <SelectItem value="all">Semua paket</SelectItem>
                <SelectItem value="BASIC">Basic</SelectItem>
                <SelectItem value="BUSINESS">Business</SelectItem>
                <SelectItem value="PRO">Pro</SelectItem>
              </SelectContent>
            </Select>
          </div>
          <Button type="submit">Terapkan</Button>
          <Button type="button" variant="outline" onClick={load} title="Muat ulang">
            <RefreshCw className="h-4 w-4" />
          </Button>
        </form>
      </Card>

      <Card className="overflow-hidden">
        {loading ? (
          <TableSkeleton />
        ) : rows.length === 0 ? (
          <div className="p-10 text-center text-sm text-slate-500">Tidak ada outlet yang cocok.</div>
        ) : (
          <div className="overflow-x-auto">
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Outlet</TableHead>
                  <TableHead>Owner</TableHead>
                  <TableHead>Status</TableHead>
                  <TableHead>Paket</TableHead>
                  <TableHead>Berlaku sampai</TableHead>
                  <TableHead className="text-right">Aksi</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {rows.map((r) => {
                  const st = STATUS_STYLE[r.status];
                  const until = r.status === "TRIAL" ? r.trial_expires_at : r.plan_expires_at ?? r.trial_expires_at;
                  return (
                    <TableRow key={r.outlet_id}>
                      <TableCell>
                        <div className="font-medium text-slate-900">{r.outlet_nama}</div>
                        <div className="text-xs text-slate-400">{r.outlet_id}</div>
                      </TableCell>
                      <TableCell>
                        <div className="text-slate-800">{r.owner_nama || "-"}</div>
                        <div className="text-xs text-slate-400">{r.owner_email}</div>
                      </TableCell>
                      <TableCell>
                        <Badge variant="outline" className={st.className}>{st.label}</Badge>
                      </TableCell>
                      <TableCell>
                        {r.status === "TRIAL" ? "Trial (Pro)" : r.plan_code ? PLAN_LABEL[r.plan_code] ?? r.plan_code : "-"}
                      </TableCell>
                      <TableCell>{formatDate(until)}</TableCell>
                      <TableCell className="text-right">
                        <div className="flex justify-end gap-2">
                          <Button size="sm" variant="outline" onClick={() => setDetailTarget(r)}>
                            <History className="mr-1 h-4 w-4" /> Riwayat
                          </Button>
                          {canGrant && (
                            <Button size="sm" onClick={() => setGrantTarget(r)}>
                              <Gift className="mr-1 h-4 w-4" /> Beri masa aktif
                            </Button>
                          )}
                        </div>
                      </TableCell>
                    </TableRow>
                  );
                })}
              </TableBody>
            </Table>
          </div>
        )}
        <div className="border-t p-3">
          <Pagination
            page={page}
            totalPages={totalPages}
            totalItems={total}
            pageSize={PAGE_SIZE}
            onPageChange={setPage}
          />
        </div>
      </Card>

      <GrantDialog
        target={grantTarget}
        onClose={() => setGrantTarget(null)}
        onDone={() => {
          setGrantTarget(null);
          load();
        }}
      />
      <DetailDialog target={detailTarget} onClose={() => setDetailTarget(null)} />
    </div>
  );
}

function GrantDialog({
  target,
  onClose,
  onDone,
}: {
  target: SubscriberRow | null;
  onClose: () => void;
  onDone: () => void;
}) {
  const [planCode, setPlanCode] = useState("BUSINESS");
  const [months, setMonths] = useState("1");
  const [note, setNote] = useState("");
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    if (target) {
      setPlanCode(target.status === "ACTIVE" && target.plan_code ? target.plan_code : "BUSINESS");
      setMonths("1");
      setNote("");
    }
  }, [target]);

  const sameActivePlan = target?.status === "ACTIVE" && target.plan_code === planCode;
  const switchingActive = target?.status === "ACTIVE" && target.plan_code !== planCode;

  const submit = async () => {
    if (!target) return;
    const m = Number(months);
    if (!Number.isInteger(m) || m < 1 || m > 36) {
      toast.error("Durasi harus 1–36 bulan");
      return;
    }
    if (!note.trim()) {
      toast.error("Isi alasan pemberian masa aktif");
      return;
    }
    setSaving(true);
    try {
      const res = await membershipService.grant({
        outlet_id: target.outlet_id,
        plan_code: planCode,
        months: m,
        note: note.trim(),
      });
      toast.success(res.message ?? "Masa aktif ditambahkan");
      onDone();
    } catch (error) {
      toast.error(errorMessage(error, "Gagal menambah masa aktif"));
    } finally {
      setSaving(false);
    }
  };

  return (
    <Dialog open={!!target} onOpenChange={(open) => !open && onClose()}>
      <DialogContent>
        <DialogHeader>
          <DialogTitle>Beri masa aktif</DialogTitle>
          <DialogDescription>
            {target?.outlet_nama} ({target?.outlet_id})
          </DialogDescription>
        </DialogHeader>
        <div className="space-y-4">
          <div className="grid grid-cols-2 gap-3">
            <div>
              <Label>Paket</Label>
              <Select value={planCode} onValueChange={setPlanCode}>
                <SelectTrigger><SelectValue /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="BASIC">Basic</SelectItem>
                  <SelectItem value="BUSINESS">Business</SelectItem>
                  <SelectItem value="PRO">Pro</SelectItem>
                </SelectContent>
              </Select>
            </div>
            <div>
              <Label>Durasi (bulan)</Label>
              <Input type="number" min={1} max={36} value={months} onChange={(e) => setMonths(e.target.value)} />
            </div>
          </div>
          <div>
            <Label>Alasan</Label>
            <Textarea
              placeholder="mis. kompensasi gangguan, promo partner"
              value={note}
              onChange={(e) => setNote(e.target.value)}
            />
          </div>
          {sameActivePlan && (
            <p className="text-xs text-slate-500">Paket sama sedang aktif: masa aktif diperpanjang dari tanggal berakhir.</p>
          )}
          {switchingActive && (
            <p className="rounded-md bg-amber-50 p-2 text-xs text-amber-800">
              Outlet sedang aktif di paket {PLAN_LABEL[target?.plan_code ?? ""] ?? target?.plan_code}. Mengganti paket
              memulai masa aktif dari hari ini dan sisa masa paket lama hangus.
            </p>
          )}
        </div>
        <DialogFooter>
          <Button variant="outline" onClick={onClose} disabled={saving}>Batal</Button>
          <Button onClick={submit} disabled={saving}>{saving ? "Menyimpan…" : "Simpan"}</Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}

function DetailDialog({ target, onClose }: { target: SubscriberRow | null; onClose: () => void }) {
  const [access, setAccess] = useState<OutletAccess | null>(null);
  const [history, setHistory] = useState<SubscriptionPurchase[]>([]);
  const [loading, setLoading] = useState(false);

  useEffect(() => {
    if (!target) return;
    let cancelled = false;
    setLoading(true);
    membershipService
      .outletDetail(target.outlet_id)
      .then((d) => {
        if (cancelled) return;
        setAccess(d?.access ?? null);
        setHistory(d?.history ?? []);
      })
      .catch((error) => toast.error(errorMessage(error, "Gagal memuat riwayat")))
      .finally(() => !cancelled && setLoading(false));
    return () => {
      cancelled = true;
    };
  }, [target]);

  return (
    <Dialog open={!!target} onOpenChange={(open) => !open && onClose()}>
      <DialogContent className="max-w-2xl">
        <DialogHeader>
          <DialogTitle>Riwayat membership</DialogTitle>
          <DialogDescription>
            {target?.outlet_nama} ({target?.outlet_id})
          </DialogDescription>
        </DialogHeader>
        {loading ? (
          <div className="py-8 text-center text-sm text-slate-500">Memuat…</div>
        ) : (
          <div className="space-y-4">
            {access && (
              <div className="rounded-lg border p-3 text-sm">
                <span className="font-medium">{STATUS_STYLE[access.status].label}</span>
                {" · "}
                {access.status === "TRIAL" ? "Trial (Pro)" : access.plan_nama}
                {" · "}sampai {formatDate(access.expires_at)}
                {access.days_left > 0 && ` (${access.days_left} hari lagi)`}
              </div>
            )}
            {history.length === 0 ? (
              <p className="text-sm text-slate-500">Belum ada pembelian.</p>
            ) : (
              <div className="max-h-80 overflow-y-auto">
                <Table>
                  <TableHeader>
                    <TableRow>
                      <TableHead>Paket</TableHead>
                      <TableHead>Periode</TableHead>
                      <TableHead>Sumber</TableHead>
                      <TableHead>Oleh</TableHead>
                    </TableRow>
                  </TableHeader>
                  <TableBody>
                    {history.map((h) => (
                      <TableRow key={h.id}>
                        <TableCell>
                          {PLAN_LABEL[h.plan_code] ?? h.plan_code} · {h.duration_months} bln
                        </TableCell>
                        <TableCell className="whitespace-nowrap">
                          {formatDate(h.period_start)} – {formatDate(h.period_end)}
                        </TableCell>
                        <TableCell>{h.store.replaceAll("_", " ")}</TableCell>
                        <TableCell className="text-xs text-slate-500">{h.actor}</TableCell>
                      </TableRow>
                    ))}
                  </TableBody>
                </Table>
              </div>
            )}
          </div>
        )}
      </DialogContent>
    </Dialog>
  );
}

export default function MembershipsPage() {
  return (
    <PermissionGate module="subscriptions" action="read">
      <MembershipsContent />
    </PermissionGate>
  );
}
