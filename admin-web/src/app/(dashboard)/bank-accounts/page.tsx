"use client";

import { useCallback, useEffect, useState } from "react";
import { toast } from "sonner";
import { Pencil, Plus, Trash2 } from "lucide-react";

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
  type BankAccount,
  type BankAccountInput,
} from "@/services/membership.service";

const EMPTY: BankAccountInput = { bank: "", number: "", name: "", sort_order: 0 };

function errorMessage(err: unknown, fallback: string) {
  const msg = (err as { response?: { data?: { message?: string } } })?.response?.data?.message;
  return msg || fallback;
}

function BankAccountsContent() {
  const canEdit = useAuthStore((s) => s.isMaster() || s.hasPermission("subscriptions", "update"));
  const [rows, setRows] = useState<BankAccount[]>([]);
  const [loading, setLoading] = useState(true);
  const [editing, setEditing] = useState<BankAccount | null>(null);
  const [formOpen, setFormOpen] = useState(false);
  const [form, setForm] = useState<BankAccountInput>(EMPTY);
  const [saving, setSaving] = useState(false);
  const [deleting, setDeleting] = useState<BankAccount | null>(null);

  const load = useCallback(async () => {
    setLoading(true);
    try {
      const res = await membershipService.listBankAccounts();
      setRows(res.data ?? []);
    } catch (err) {
      toast.error(errorMessage(err, "Gagal memuat rekening"));
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    load();
  }, [load]);

  const openCreate = () => {
    setEditing(null);
    setForm({ ...EMPTY, sort_order: rows.length });
    setFormOpen(true);
  };

  const openEdit = (row: BankAccount) => {
    setEditing(row);
    setForm({ bank: row.bank, number: row.number, name: row.name, sort_order: row.sort_order, is_active: row.is_active });
    setFormOpen(true);
  };

  const save = async () => {
    if (!form.bank.trim() || !form.number.trim() || !form.name.trim()) {
      toast.error("Bank, nomor rekening, dan nama pemilik wajib diisi");
      return;
    }
    setSaving(true);
    try {
      if (editing) {
        await membershipService.updateBankAccount(editing.id, form);
        toast.success("Rekening diperbarui");
      } else {
        await membershipService.createBankAccount(form);
        toast.success("Rekening ditambahkan");
      }
      setFormOpen(false);
      load();
    } catch (err) {
      toast.error(errorMessage(err, "Gagal menyimpan rekening"));
    } finally {
      setSaving(false);
    }
  };

  const toggleActive = async (row: BankAccount) => {
    try {
      await membershipService.updateBankAccount(row.id, {
        bank: row.bank,
        number: row.number,
        name: row.name,
        sort_order: row.sort_order,
        is_active: !row.is_active,
      });
      toast.success(row.is_active ? "Rekening dinonaktifkan" : "Rekening diaktifkan");
      load();
    } catch (err) {
      toast.error(errorMessage(err, "Gagal mengubah status rekening"));
    }
  };

  const confirmDelete = async () => {
    if (!deleting) return;
    try {
      await membershipService.deleteBankAccount(deleting.id);
      toast.success("Rekening dihapus");
      setDeleting(null);
      load();
    } catch (err) {
      toast.error(errorMessage(err, "Gagal menghapus rekening"));
    }
  };

  const activeCount = rows.filter((r) => r.is_active).length;

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-start justify-between gap-3">
        <div>
          <h1 className="text-xl font-semibold">Rekening Transfer</h1>
          <p className="text-sm text-muted-foreground">
            Rekening tujuan untuk pembayaran membership lewat transfer manual. Hanya rekening aktif yang
            ditampilkan ke pembeli di aplikasi.
          </p>
        </div>
        {canEdit && (
          <Button onClick={openCreate}>
            <Plus className="mr-2 h-4 w-4" />
            Tambah rekening
          </Button>
        )}
      </div>

      {!loading && activeCount === 0 && (
        <Card className="border-amber-200 bg-amber-50 p-4 text-sm text-amber-800">
          Belum ada rekening aktif, jadi opsi transfer manual tidak muncul di aplikasi.
        </Card>
      )}

      <Card className="p-0">
        {loading ? (
          <TableSkeleton rows={4} />
        ) : (
          <Table>
            <TableHeader>
              <TableRow>
                <TableHead>Bank</TableHead>
                <TableHead>Nomor rekening</TableHead>
                <TableHead>Atas nama</TableHead>
                <TableHead>Urutan</TableHead>
                <TableHead>Status</TableHead>
                {canEdit && <TableHead className="text-right">Aksi</TableHead>}
              </TableRow>
            </TableHeader>
            <TableBody>
              {rows.length === 0 ? (
                <TableRow>
                  <TableCell colSpan={canEdit ? 6 : 5} className="py-8 text-center text-muted-foreground">
                    Belum ada rekening.
                  </TableCell>
                </TableRow>
              ) : (
                rows.map((row) => (
                  <TableRow key={row.id}>
                    <TableCell className="font-medium">{row.bank}</TableCell>
                    <TableCell className="font-mono">{row.number}</TableCell>
                    <TableCell>{row.name}</TableCell>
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
                        <Button size="icon" variant="ghost" onClick={() => setDeleting(row)} aria-label="Hapus">
                          <Trash2 className="h-4 w-4 text-rose-600" />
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
            <DialogTitle>{editing ? "Ubah rekening" : "Tambah rekening"}</DialogTitle>
            <DialogDescription>Pastikan nomor dan nama pemilik sesuai buku tabungan.</DialogDescription>
          </DialogHeader>
          <div className="space-y-3">
            <div className="space-y-1">
              <Label htmlFor="bank">Bank</Label>
              <Input
                id="bank"
                placeholder="BCA"
                maxLength={50}
                value={form.bank}
                onChange={(e) => setForm({ ...form, bank: e.target.value })}
              />
            </div>
            <div className="space-y-1">
              <Label htmlFor="number">Nomor rekening</Label>
              <Input
                id="number"
                inputMode="numeric"
                maxLength={50}
                value={form.number}
                onChange={(e) => setForm({ ...form, number: e.target.value })}
              />
            </div>
            <div className="space-y-1">
              <Label htmlFor="name">Atas nama</Label>
              <Input
                id="name"
                maxLength={100}
                value={form.name}
                onChange={(e) => setForm({ ...form, name: e.target.value })}
              />
            </div>
            <div className="space-y-1">
              <Label htmlFor="sort">Urutan tampil</Label>
              <Input
                id="sort"
                type="number"
                min={0}
                value={form.sort_order ?? 0}
                onChange={(e) => setForm({ ...form, sort_order: Number(e.target.value) || 0 })}
              />
            </div>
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

      <Dialog open={!!deleting} onOpenChange={(open) => !open && setDeleting(null)}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Hapus rekening?</DialogTitle>
            <DialogDescription>
              {deleting ? `${deleting.bank} ${deleting.number} a.n. ${deleting.name}` : ""} akan dihapus dan tidak
              lagi ditampilkan ke pembeli. Order yang sudah dibuat tidak terpengaruh.
            </DialogDescription>
          </DialogHeader>
          <DialogFooter>
            <Button variant="outline" onClick={() => setDeleting(null)}>
              Batal
            </Button>
            <Button variant="destructive" onClick={confirmDelete}>
              Hapus
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </div>
  );
}

export default function BankAccountsPage() {
  return (
    <PermissionGate module="subscriptions" action="read">
      <BankAccountsContent />
    </PermissionGate>
  );
}
