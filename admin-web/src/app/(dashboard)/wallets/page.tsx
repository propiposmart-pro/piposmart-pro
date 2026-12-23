"use client";

import { useCallback, useEffect, useState } from "react";
import { toast } from "sonner";
import { Search } from "lucide-react";

import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";
import PermissionGate from "@/components/shared/permission-gate";
import TableSkeleton from "@/components/shared/table-skeleton";
import { useAuthStore } from "@/store/use-auth-store";
import {
  membershipService,
  type WalletEntry,
  type WalletEntryType,
  type WalletRow,
} from "@/services/membership.service";

const rupiah = (n: number) =>
  new Intl.NumberFormat("id-ID", { style: "currency", currency: "IDR", maximumFractionDigits: 0 }).format(n);

const formatDateTime = (s: string | null | undefined) =>
  s ? new Date(s).toLocaleString("id-ID", { dateStyle: "medium", timeStyle: "short" }) : "-";

const TYPE_STYLE: Record<WalletEntryType, { label: string; className: string }> = {
  TOPUP: { label: "Top up", className: "border-emerald-200 bg-emerald-50 text-emerald-700" },
  BONUS: { label: "Bonus", className: "border-teal-200 bg-teal-50 text-teal-700" },
  PURCHASE: { label: "Membership", className: "border-indigo-200 bg-indigo-50 text-indigo-700" },
  ADJUST: { label: "Koreksi", className: "border-amber-200 bg-amber-50 text-amber-700" },
  REFUND: { label: "Refund", className: "border-rose-200 bg-rose-50 text-rose-700" },
};

function errorMessage(err: unknown, fallback: string) {
  const msg = (err as { response?: { data?: { message?: string } } })?.response?.data?.message;
  return msg || fallback;
}

function WalletsContent() {
  const canEdit = useAuthStore((s) => s.isMaster() || s.hasPermission("subscriptions", "update"));
  const [rows, setRows] = useState<WalletRow[]>([]);
  const [total, setTotal] = useState(0);
  const [page, setPage] = useState(1);
  const [search, setSearch] = useState("");
  const [query, setQuery] = useState("");
  const [loading, setLoading] = useState(true);

  const [selected, setSelected] = useState<WalletRow | null>(null);
  const [entries, setEntries] = useState<WalletEntry[]>([]);
  const [balance, setBalance] = useState(0);
  const [entriesLoading, setEntriesLoading] = useState(false);

  const [adjustOpen, setAdjustOpen] = useState(false);
  const [adjustSign, setAdjustSign] = useState<1 | -1>(1);
  const [adjustAmount, setAdjustAmount] = useState("");
  const [adjustNote, setAdjustNote] = useState("");
  const [saving, setSaving] = useState(false);
  const limit = 20;

  const load = useCallback(async () => {
    setLoading(true);
    try {
      const res = await membershipService.listWallets({ search: query || undefined, page, limit });
      setRows(res.data?.data ?? []);
      setTotal(res.data?.total ?? 0);
    } catch (err) {
      toast.error(errorMessage(err, "Gagal memuat saldo"));
    } finally {
      setLoading(false);
    }
  }, [query, page]);

  useEffect(() => {
    load();
  }, [load]);

  const openOwner = useCallback(async (row: WalletRow) => {
    setSelected(row);
    setEntriesLoading(true);
    try {
      const res = await membershipService.walletEntries(row.owner_id);
      setEntries(res.data?.data ?? []);
      setBalance(res.data?.balance ?? 0);
    } catch (err) {
      toast.error(errorMessage(err, "Gagal memuat mutasi"));
    } finally {
      setEntriesLoading(false);
    }
  }, []);

  const submitAdjust = async () => {
    if (!selected) return;
    const amount = (Number(adjustAmount) || 0) * adjustSign;
    if (!amount) {
      toast.error("Nominal koreksi wajib diisi");
      return;
    }
    if (!adjustNote.trim()) {
      toast.error("Alasan koreksi wajib diisi");
      return;
    }
    setSaving(true);
    try {
      await membershipService.adjustWallet(selected.owner_id, amount, adjustNote.trim());
      toast.success("Saldo dikoreksi");
      setAdjustOpen(false);
      setAdjustAmount("");
      setAdjustNote("");
      openOwner(selected);
      load();
    } catch (err) {
      toast.error(errorMessage(err, "Gagal mengoreksi saldo"));
    } finally {
      setSaving(false);
    }
  };

  const pages = Math.max(1, Math.ceil(total / limit));

  return (
    <div className="space-y-4">
      <div>
        <h1 className="text-xl font-semibold">Saldo Owner</h1>
        <p className="max-w-2xl text-sm text-muted-foreground">
          Saldo top up per owner, bisa dipakai untuk aktivasi membership di semua outlet miliknya. Saldo tidak bisa
          ditarik; koreksi manual selalu tercatat dengan alasan.
        </p>
      </div>

      <form
        className="flex max-w-md gap-2"
        onSubmit={(e) => {
          e.preventDefault();
          setPage(1);
          setQuery(search.trim());
        }}
      >
        <Input placeholder="Cari nama atau email owner" value={search} onChange={(e) => setSearch(e.target.value)} />
        <Button type="submit" variant="outline">
          <Search className="h-4 w-4" />
        </Button>
      </form>

      <Card className="p-0">
        {loading ? (
          <TableSkeleton rows={6} />
        ) : (
          <Table>
            <TableHeader>
              <TableRow>
                <TableHead>Owner</TableHead>
                <TableHead>Outlet</TableHead>
                <TableHead className="text-right">Saldo</TableHead>
                <TableHead>Terakhir berubah</TableHead>
              </TableRow>
            </TableHeader>
            <TableBody>
              {rows.length === 0 ? (
                <TableRow>
                  <TableCell colSpan={4} className="py-8 text-center text-muted-foreground">
                    {query ? "Owner tidak ditemukan." : "Belum ada owner yang punya saldo."}
                  </TableCell>
                </TableRow>
              ) : (
                rows.map((r) => (
                  <TableRow key={r.owner_id} className="cursor-pointer" onClick={() => openOwner(r)}>
                    <TableCell>
                      <div className="font-medium">{r.owner_nama}</div>
                      <div className="text-xs text-slate-400">{r.owner_email}</div>
                    </TableCell>
                    <TableCell>{r.outlet_count}</TableCell>
                    <TableCell className="text-right font-mono font-semibold">{rupiah(r.balance)}</TableCell>
                    <TableCell className="text-xs">{formatDateTime(r.updated_at)}</TableCell>
                  </TableRow>
                ))
              )}
            </TableBody>
          </Table>
        )}
      </Card>

      {pages > 1 && (
        <div className="flex items-center justify-end gap-2 text-sm">
          <Button size="sm" variant="outline" disabled={page <= 1} onClick={() => setPage(page - 1)}>
            Sebelumnya
          </Button>
          <span>
            {page} / {pages}
          </span>
          <Button size="sm" variant="outline" disabled={page >= pages} onClick={() => setPage(page + 1)}>
            Berikutnya
          </Button>
        </div>
      )}

      <Dialog open={!!selected} onOpenChange={(o) => !o && setSelected(null)}>
        <DialogContent className="max-w-3xl">
          <DialogHeader>
            <DialogTitle>{selected?.owner_nama}</DialogTitle>
            <DialogDescription>
              {selected?.owner_email} · {selected?.outlet_count} outlet
            </DialogDescription>
          </DialogHeader>
          <div className="flex items-center justify-between rounded-lg border bg-slate-50 p-4">
            <div>
              <div className="text-xs text-muted-foreground">Saldo saat ini</div>
              <div className="text-2xl font-semibold">{rupiah(balance)}</div>
            </div>
            {canEdit && (
              <Button variant="outline" onClick={() => setAdjustOpen(true)}>
                Koreksi saldo
              </Button>
            )}
          </div>
          <div className="max-h-[50vh] overflow-y-auto">
            {entriesLoading ? (
              <TableSkeleton rows={5} />
            ) : entries.length === 0 ? (
              <p className="py-8 text-center text-sm text-muted-foreground">Belum ada mutasi.</p>
            ) : (
              <Table>
                <TableHeader>
                  <TableRow>
                    <TableHead>Waktu</TableHead>
                    <TableHead>Jenis</TableHead>
                    <TableHead>Keterangan</TableHead>
                    <TableHead className="text-right">Mutasi</TableHead>
                    <TableHead className="text-right">Saldo</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {entries.map((e) => (
                    <TableRow key={e.id}>
                      <TableCell className="whitespace-nowrap text-xs">{formatDateTime(e.created_at)}</TableCell>
                      <TableCell>
                        <Badge variant="outline" className={TYPE_STYLE[e.type]?.className}>
                          {TYPE_STYLE[e.type]?.label ?? e.type}
                        </Badge>
                      </TableCell>
                      <TableCell className="text-xs">
                        <div>{e.note || "-"}</div>
                        <div className="font-mono text-slate-400">
                          {e.outlet_id ? `${e.outlet_id} · ` : ""}
                          {e.ref} · {e.actor}
                        </div>
                      </TableCell>
                      <TableCell
                        className={`text-right font-mono ${e.amount < 0 ? "text-rose-600" : "text-emerald-700"}`}
                      >
                        {e.amount > 0 ? "+" : ""}
                        {rupiah(e.amount)}
                      </TableCell>
                      <TableCell className="text-right font-mono">{rupiah(e.balance_after)}</TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
            )}
          </div>
        </DialogContent>
      </Dialog>

      <Dialog open={adjustOpen} onOpenChange={setAdjustOpen}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Koreksi saldo</DialogTitle>
            <DialogDescription>
              {selected?.owner_nama} · saldo {rupiah(balance)}. Saldo tidak bisa dibuat minus.
            </DialogDescription>
          </DialogHeader>
          <div className="space-y-3">
            <div className="flex gap-2">
              <Button
                type="button"
                variant={adjustSign === 1 ? "default" : "outline"}
                onClick={() => setAdjustSign(1)}
              >
                Tambah
              </Button>
              <Button
                type="button"
                variant={adjustSign === -1 ? "destructive" : "outline"}
                onClick={() => setAdjustSign(-1)}
              >
                Kurangi
              </Button>
            </div>
            <div className="space-y-1">
              <Label htmlFor="adj-amount">Nominal (Rp)</Label>
              <Input
                id="adj-amount"
                type="number"
                min={1}
                value={adjustAmount}
                onChange={(e) => setAdjustAmount(e.target.value)}
              />
            </div>
            <div className="space-y-1">
              <Label htmlFor="adj-note">Alasan</Label>
              <Input
                id="adj-note"
                maxLength={255}
                placeholder="Mis. kompensasi gangguan, salah input top up"
                value={adjustNote}
                onChange={(e) => setAdjustNote(e.target.value)}
              />
            </div>
          </div>
          <DialogFooter>
            <Button variant="outline" onClick={() => setAdjustOpen(false)} disabled={saving}>
              Batal
            </Button>
            <Button onClick={submitAdjust} disabled={saving}>
              {saving ? "Menyimpan..." : "Simpan koreksi"}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </div>
  );
}

export default function WalletsPage() {
  return (
    <PermissionGate module="subscriptions" action="read">
      <WalletsContent />
    </PermissionGate>
  );
}
