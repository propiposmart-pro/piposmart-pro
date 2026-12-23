"use client";

import { useCallback, useEffect, useState } from "react";
import { toast } from "sonner";
import { Check, ExternalLink, RefreshCw, X } from "lucide-react";

import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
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
import { resolveUploadUrl } from "@/lib/upload-url";
import { useAuthStore } from "@/store/use-auth-store";
import {
  membershipService,
  type PaymentOrderRow,
  type PaymentOrderStatus,
} from "@/services/membership.service";

const PAGE_SIZE = 20;

const STATUS_STYLE: Record<PaymentOrderStatus, { label: string; className: string }> = {
  PENDING: { label: "Menunggu bayar", className: "bg-slate-50 text-slate-700 border-slate-200" },
  WAITING_REVIEW: { label: "Perlu verifikasi", className: "bg-amber-50 text-amber-700 border-amber-200" },
  PAID: { label: "Lunas", className: "bg-emerald-50 text-emerald-700 border-emerald-200" },
  REJECTED: { label: "Ditolak", className: "bg-rose-50 text-rose-700 border-rose-200" },
  EXPIRED: { label: "Kedaluwarsa", className: "bg-slate-50 text-slate-500 border-slate-200" },
  CANCELLED: { label: "Dibatalkan", className: "bg-slate-50 text-slate-500 border-slate-200" },
};

const rupiah = (n: number) =>
  new Intl.NumberFormat("id-ID", { style: "currency", currency: "IDR", maximumFractionDigits: 0 }).format(n);

function orderLabel(r: PaymentOrderRow) {
  if (r.kind === "TOPUP") {
    const bonus = r.bonus ? ` + bonus ${rupiah(r.bonus)}` : "";
    return `Top up saldo ${rupiah(r.base_amount)}${bonus}`;
  }
  return `${r.plan_code} · ${r.duration_months} bln`;
}

function formatDateTime(value?: string | null) {
  if (!value) return "-";
  const d = new Date(value);
  if (Number.isNaN(d.getTime())) return "-";
  return d.toLocaleString("id-ID", { day: "numeric", month: "short", year: "numeric", hour: "2-digit", minute: "2-digit" });
}

function errorMessage(error: unknown, fallback: string) {
  if (typeof error === "object" && error !== null && "response" in error) {
    const msg = (error as { response?: { data?: { message?: string } } }).response?.data?.message;
    if (msg) return msg;
  }
  return fallback;
}

function PaymentOrdersContent() {
  const canReview = useAuthStore((s) => s.isMaster() || s.hasPermission("subscriptions", "update"));

  const [rows, setRows] = useState<PaymentOrderRow[]>([]);
  const [total, setTotal] = useState(0);
  const [page, setPage] = useState(1);
  const [status, setStatus] = useState<string>("WAITING_REVIEW");
  const [method, setMethod] = useState<string>("ALL");
  const [loading, setLoading] = useState(true);
  const [selected, setSelected] = useState<PaymentOrderRow | null>(null);
  const [rejecting, setRejecting] = useState(false);
  const [reason, setReason] = useState("");
  const [busy, setBusy] = useState(false);

  const load = useCallback(async () => {
    setLoading(true);
    try {
      const q = new URLSearchParams({ page: String(page), limit: String(PAGE_SIZE) });
      if (status !== "ALL") q.set("status", status);
      if (method !== "ALL") q.set("method", method);
      const res = await membershipService.listOrders(q.toString());
      setRows(res?.data ?? []);
      setTotal(res?.total ?? 0);
    } catch (error) {
      toast.error(errorMessage(error, "Gagal memuat order pembayaran"));
    } finally {
      setLoading(false);
    }
  }, [page, status, method]);

  useEffect(() => {
    load();
  }, [load]);

  const closeDialog = () => {
    setSelected(null);
    setRejecting(false);
    setReason("");
  };

  const approve = async () => {
    if (!selected) return;
    setBusy(true);
    try {
      await membershipService.approveOrder(selected.id);
      toast.success("Pembayaran disetujui, membership outlet aktif");
      closeDialog();
      load();
    } catch (error) {
      toast.error(errorMessage(error, "Gagal menyetujui pembayaran"));
    } finally {
      setBusy(false);
    }
  };

  const reject = async () => {
    if (!selected || !reason.trim()) return;
    setBusy(true);
    try {
      await membershipService.rejectOrder(selected.id, reason.trim());
      toast.success("Bukti transfer ditolak, owner diberi notifikasi");
      closeDialog();
      load();
    } catch (error) {
      toast.error(errorMessage(error, "Gagal menolak bukti"));
    } finally {
      setBusy(false);
    }
  };

  const canAct =
    canReview &&
    selected?.method === "MANUAL" &&
    (selected.status === "WAITING_REVIEW" || selected.status === "PENDING" ||
      selected.status === "REJECTED" || selected.status === "EXPIRED");

  return (
    <div className="space-y-6">
      <div className="flex flex-col gap-1">
        <h1 className="text-2xl font-bold text-slate-900">Verifikasi Pembayaran</h1>
        <p className="text-sm text-slate-500">
          Order membership lewat Duitku dan transfer manual. Transfer manual aktif setelah disetujui di sini;
          cocokkan nominal (termasuk kode unik) dengan mutasi rekening.
        </p>
      </div>

      <Card className="p-4">
        <div className="mb-4 flex flex-wrap items-center gap-3">
          <Select value={status} onValueChange={(v) => { setStatus(v); setPage(1); }}>
            <SelectTrigger className="w-48"><SelectValue /></SelectTrigger>
            <SelectContent>
              <SelectItem value="ALL">Semua status</SelectItem>
              {Object.entries(STATUS_STYLE).map(([k, v]) => (
                <SelectItem key={k} value={k}>{v.label}</SelectItem>
              ))}
            </SelectContent>
          </Select>
          <Select value={method} onValueChange={(v) => { setMethod(v); setPage(1); }}>
            <SelectTrigger className="w-44"><SelectValue /></SelectTrigger>
            <SelectContent>
              <SelectItem value="ALL">Semua metode</SelectItem>
              <SelectItem value="MANUAL">Transfer manual</SelectItem>
              <SelectItem value="DUITKU">Duitku</SelectItem>
            </SelectContent>
          </Select>
          <Button variant="outline" size="sm" onClick={load} className="ml-auto">
            <RefreshCw className="mr-2 h-4 w-4" /> Muat ulang
          </Button>
        </div>

        {loading ? (
          <TableSkeleton />
        ) : rows.length === 0 ? (
          <p className="py-10 text-center text-sm text-slate-500">Tidak ada order.</p>
        ) : (
          <div className="overflow-x-auto">
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Dibuat</TableHead>
                  <TableHead>Outlet</TableHead>
                  <TableHead>Paket</TableHead>
                  <TableHead>Metode</TableHead>
                  <TableHead className="text-right">Nominal</TableHead>
                  <TableHead>Status</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {rows.map((r) => (
                  <TableRow key={r.id} className="cursor-pointer" onClick={() => setSelected(r)}>
                    <TableCell className="whitespace-nowrap text-xs">{formatDateTime(r.created_at)}</TableCell>
                    <TableCell>
                      <div className="font-medium">{r.outlet_nama || "-"}</div>
                      <div className="font-mono text-xs text-slate-400">{r.outlet_id}</div>
                    </TableCell>
                    <TableCell>{orderLabel(r)}</TableCell>
                    <TableCell>{r.method === "MANUAL" ? "Transfer" : "Duitku"}</TableCell>
                    <TableCell className="text-right font-mono">{rupiah(r.amount)}</TableCell>
                    <TableCell>
                      <Badge variant="outline" className={STATUS_STYLE[r.status]?.className}>
                        {STATUS_STYLE[r.status]?.label ?? r.status}
                      </Badge>
                    </TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          </div>
        )}
        <Pagination
          page={page}
          totalPages={Math.max(1, Math.ceil(total / PAGE_SIZE))}
          totalItems={total}
          pageSize={PAGE_SIZE}
          onPageChange={setPage}
        />
      </Card>

      <Dialog open={!!selected} onOpenChange={(o) => !o && closeDialog()}>
        <DialogContent className="max-w-lg">
          <DialogHeader>
            <DialogTitle>Order {selected?.id}</DialogTitle>
            <DialogDescription>
              {selected?.outlet_nama} · {selected ? orderLabel(selected) : ""}
            </DialogDescription>
          </DialogHeader>
          {selected && (
            <div className="space-y-3 text-sm">
              <div className="grid grid-cols-2 gap-2">
                <span className="text-slate-500">Nominal</span>
                <span className="font-mono font-semibold">{rupiah(selected.amount)}</span>
                {selected.unique_code > 0 && (
                  <>
                    <span className="text-slate-500">Harga + kode unik</span>
                    <span className="font-mono">{rupiah(selected.base_amount)} + {selected.unique_code}</span>
                  </>
                )}
                <span className="text-slate-500">Status</span>
                <span>{STATUS_STYLE[selected.status]?.label ?? selected.status}</span>
                {selected.paid_at && (
                  <>
                    <span className="text-slate-500">Lunas</span>
                    <span>{formatDateTime(selected.paid_at)}</span>
                  </>
                )}
                {selected.reviewed_by && (
                  <>
                    <span className="text-slate-500">Diperiksa oleh</span>
                    <span>{selected.reviewed_by}</span>
                  </>
                )}
                {selected.reject_reason && (
                  <>
                    <span className="text-slate-500">Alasan tolak</span>
                    <span>{selected.reject_reason}</span>
                  </>
                )}
              </div>
              {selected.proof_note && <p className="text-slate-600">Catatan: {selected.proof_note}</p>}
              {selected.proof_url ? (
                <a href={resolveUploadUrl(selected.proof_url)} target="_blank" rel="noreferrer" className="block">
                  <img
                    src={resolveUploadUrl(selected.proof_url)}
                    alt="Bukti transfer"
                    className="max-h-80 w-full rounded-md border object-contain"
                  />
                  <span className="mt-1 inline-flex items-center gap-1 text-xs text-sky-700">
                    Buka ukuran penuh <ExternalLink className="h-3 w-3" />
                  </span>
                </a>
              ) : selected.method === "MANUAL" ? (
                <p className="text-slate-500">Belum ada bukti transfer.</p>
              ) : null}
              {rejecting && (
                <div className="space-y-1">
                  <Label>Alasan penolakan (dikirim ke owner)</Label>
                  <Textarea value={reason} onChange={(e) => setReason(e.target.value)} rows={3} />
                </div>
              )}
            </div>
          )}
          {canAct && (
            <DialogFooter className="gap-2">
              {rejecting ? (
                <>
                  <Button variant="outline" onClick={() => setRejecting(false)} disabled={busy}>Batal</Button>
                  <Button variant="destructive" onClick={reject} disabled={busy || !reason.trim()}>
                    <X className="mr-2 h-4 w-4" /> Tolak bukti
                  </Button>
                </>
              ) : (
                <>
                  {selected?.status === "WAITING_REVIEW" && (
                    <Button variant="outline" onClick={() => setRejecting(true)} disabled={busy}>
                      <X className="mr-2 h-4 w-4" /> Tolak
                    </Button>
                  )}
                  <Button onClick={approve} disabled={busy}>
                    <Check className="mr-2 h-4 w-4" /> Setujui & aktifkan
                  </Button>
                </>
              )}
            </DialogFooter>
          )}
        </DialogContent>
      </Dialog>
    </div>
  );
}

export default function PaymentOrdersPage() {
  return (
    <PermissionGate module="subscriptions" action="read">
      <PaymentOrdersContent />
    </PermissionGate>
  );
}
