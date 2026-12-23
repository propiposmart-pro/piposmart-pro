"use client";

import { useCallback, useEffect, useState } from "react";
import { toast } from "sonner";
import { Pencil, Plus } from "lucide-react";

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
  type TopupPackage,
  type TopupPackageInput,
} from "@/services/membership.service";

const rupiah = (n: number) =>
  new Intl.NumberFormat("id-ID", { style: "currency", currency: "IDR", maximumFractionDigits: 0 }).format(n);

function errorMessage(err: unknown, fallback: string) {
  const msg = (err as { response?: { data?: { message?: string } } })?.response?.data?.message;
  return msg || fallback;
}

type Form = { id: string; amount: string; bonus: string; ios_product_id: string; sort_order: string };
const EMPTY: Form = { id: "", amount: "", bonus: "0", ios_product_id: "", sort_order: "0" };

function TopupPackagesContent() {
  const canEdit = useAuthStore((s) => s.isMaster() || s.hasPermission("subscriptions", "update"));
  const [rows, setRows] = useState<TopupPackage[]>([]);
  const [loading, setLoading] = useState(true);
  const [editing, setEditing] = useState<TopupPackage | null>(null);
  const [formOpen, setFormOpen] = useState(false);
  const [form, setForm] = useState<Form>(EMPTY);
  const [saving, setSaving] = useState(false);

  const load = useCallback(async () => {
    setLoading(true);
    try {
      const res = await membershipService.listTopupPackages();
      setRows(res.data ?? []);
    } catch (err) {
      toast.error(errorMessage(err, "Gagal memuat paket top up"));
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    load();
  }, [load]);

  const openCreate = () => {
    setEditing(null);
    setForm({ ...EMPTY, sort_order: String(rows.length + 1) });
    setFormOpen(true);
  };

  const openEdit = (row: TopupPackage) => {
    setEditing(row);
    setForm({
      id: row.id,
      amount: String(row.amount),
      bonus: String(row.bonus),
      ios_product_id: row.ios_product_id,
      sort_order: String(row.sort_order),
    });
    setFormOpen(true);
  };

  const save = async () => {
    const input: TopupPackageInput = {
      amount: Number(form.amount) || 0,
      bonus: Number(form.bonus) || 0,
      sort_order: Number(form.sort_order) || 0,
    };
    if (form.ios_product_id.trim()) input.ios_product_id = form.ios_product_id.trim();
    setSaving(true);
    try {
      if (editing) {
        await membershipService.updateTopupPackage(editing.id, input);
        toast.success("Paket top up diperbarui");
      } else {
        await membershipService.createTopupPackage({ ...input, id: form.id.trim() });
        toast.success("Paket top up ditambahkan");
      }
      setFormOpen(false);
      load();
    } catch (err) {
      toast.error(errorMessage(err, "Gagal menyimpan paket top up"));
    } finally {
      setSaving(false);
    }
  };

  const toggleActive = async (row: TopupPackage) => {
    try {
      await membershipService.updateTopupPackage(row.id, { is_active: !row.is_active });
      toast.success(row.is_active ? "Paket dinonaktifkan" : "Paket diaktifkan");
      load();
    } catch (err) {
      toast.error(errorMessage(err, "Gagal mengubah status paket"));
    }
  };

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-start justify-between gap-3">
        <div>
          <h1 className="text-xl font-semibold">Paket Top Up</h1>
          <p className="max-w-2xl text-sm text-muted-foreground">
            Satu daftar nominal untuk semua platform. Android membayar nominal lewat Duitku atau transfer; iOS membeli
            produk App Store dengan ID di bawah. Saldo yang masuk selalu nominal + bonus, dan saldo tidak bisa ditarik.
          </p>
        </div>
        {canEdit && (
          <Button onClick={openCreate}>
            <Plus className="mr-2 h-4 w-4" />
            Tambah paket
          </Button>
        )}
      </div>

      <Card className="border-sky-200 bg-sky-50 p-4 text-sm text-sky-800">
        Harga produk iOS diatur di App Store Connect dan harus sama dengan nominal di sini. Kalau nominal diubah,
        ubah juga harga produk App Store-nya.
      </Card>

      <Card className="p-0">
        {loading ? (
          <TableSkeleton rows={5} />
        ) : (
          <Table>
            <TableHeader>
              <TableRow>
                <TableHead>Paket</TableHead>
                <TableHead className="text-right">Nominal</TableHead>
                <TableHead className="text-right">Bonus</TableHead>
                <TableHead className="text-right">Saldo masuk</TableHead>
                <TableHead>Produk App Store</TableHead>
                <TableHead>Urutan</TableHead>
                <TableHead>Status</TableHead>
                {canEdit && <TableHead className="text-right">Aksi</TableHead>}
              </TableRow>
            </TableHeader>
            <TableBody>
              {rows.length === 0 ? (
                <TableRow>
                  <TableCell colSpan={8} className="py-8 text-center text-muted-foreground">
                    Belum ada paket top up.
                  </TableCell>
                </TableRow>
              ) : (
                rows.map((row) => (
                  <TableRow key={row.id}>
                    <TableCell className="font-mono text-xs">{row.id}</TableCell>
                    <TableCell className="text-right font-medium">{rupiah(row.amount)}</TableCell>
                    <TableCell className="text-right text-emerald-700">
                      {row.bonus > 0 ? `+${rupiah(row.bonus)}` : "-"}
                    </TableCell>
                    <TableCell className="text-right font-semibold">{rupiah(row.amount + row.bonus)}</TableCell>
                    <TableCell className="font-mono text-xs">{row.ios_product_id}</TableCell>
                    <TableCell>{row.sort_order}</TableCell>
                    <TableCell>
                      <Badge
                        variant="outline"
                        className={
                          row.is_active
                            ? "border-emerald-200 bg-emerald-50 text-emerald-700"
                            : "border-slate-200 bg-slate-50 text-slate-500"
                        }
                      >
                        {row.is_active ? "Aktif" : "Nonaktif"}
                      </Badge>
                    </TableCell>
                    {canEdit && (
                      <TableCell className="space-x-1 text-right">
                        <Button size="sm" variant="outline" onClick={() => toggleActive(row)}>
                          {row.is_active ? "Nonaktifkan" : "Aktifkan"}
                        </Button>
                        <Button size="icon" variant="ghost" onClick={() => openEdit(row)} aria-label="Ubah">
                          <Pencil className="h-4 w-4" />
                        </Button>
                      </TableCell>
                    )}
                  </TableRow>
                ))
              )}
            </TableBody>
          </Table>
        )}
      </Card>

      <Dialog open={formOpen} onOpenChange={setFormOpen}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>{editing ? `Ubah ${editing.id}` : "Tambah paket top up"}</DialogTitle>
            <DialogDescription>Nominal Rp 10.000 – Rp 100.000.000. Bonus tidak boleh melebihi nominal.</DialogDescription>
          </DialogHeader>
          <div className="space-y-3">
            {!editing && (
              <div className="space-y-1">
                <Label htmlFor="tp-id">ID paket</Label>
                <Input
                  id="tp-id"
                  placeholder="topup_3000k"
                  maxLength={50}
                  value={form.id}
                  onChange={(e) => setForm({ ...form, id: e.target.value })}
                />
              </div>
            )}
            <div className="grid grid-cols-2 gap-3">
              <div className="space-y-1">
                <Label htmlFor="tp-amount">Nominal (Rp)</Label>
                <Input
                  id="tp-amount"
                  type="number"
                  min={10000}
                  value={form.amount}
                  onChange={(e) => setForm({ ...form, amount: e.target.value })}
                />
              </div>
              <div className="space-y-1">
                <Label htmlFor="tp-bonus">Bonus saldo (Rp)</Label>
                <Input
                  id="tp-bonus"
                  type="number"
                  min={0}
                  value={form.bonus}
                  onChange={(e) => setForm({ ...form, bonus: e.target.value })}
                />
              </div>
            </div>
            <div className="space-y-1">
              <Label htmlFor="tp-ios">ID produk App Store (consumable)</Label>
              <Input
                id="tp-ios"
                placeholder="Otomatis: id.piposmart.pro.<ID paket>"
                maxLength={100}
                value={form.ios_product_id}
                onChange={(e) => setForm({ ...form, ios_product_id: e.target.value })}
              />
            </div>
            <div className="space-y-1">
              <Label htmlFor="tp-sort">Urutan tampil</Label>
              <Input
                id="tp-sort"
                type="number"
                min={0}
                value={form.sort_order}
                onChange={(e) => setForm({ ...form, sort_order: e.target.value })}
              />
            </div>
            <p className="text-sm text-muted-foreground">
              Saldo masuk: <b>{rupiah((Number(form.amount) || 0) + (Number(form.bonus) || 0))}</b>
            </p>
          </div>
          <DialogFooter>
            <Button variant="outline" onClick={() => setFormOpen(false)} disabled={saving}>
              Batal
            </Button>
            <Button onClick={save} disabled={saving}>
              {saving ? "Menyimpan..." : "Simpan"}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </div>
  );
}

export default function TopupPackagesPage() {
  return (
    <PermissionGate module="subscriptions" action="read">
      <TopupPackagesContent />
    </PermissionGate>
  );
}
