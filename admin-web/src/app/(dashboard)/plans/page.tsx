"use client";

import { useCallback, useEffect, useState } from "react";
import { toast } from "sonner";
import { Save } from "lucide-react";

import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { Checkbox } from "@/components/ui/checkbox";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import PermissionGate from "@/components/shared/permission-gate";
import { useAuthStore } from "@/store/use-auth-store";
import {
  FEATURE_OPTIONS,
  membershipService,
  type Plan,
  type PlanProduct,
} from "@/services/membership.service";

function errorMessage(error: unknown, fallback: string) {
  if (typeof error === "object" && error !== null && "response" in error) {
    const msg = (error as { response?: { data?: { message?: string } } }).response?.data?.message;
    if (msg) return msg;
  }
  return fallback;
}

type Draft = {
  nama: string;
  deskripsi: string;
  features: string[];
  max_pegawai: string;
  is_active: boolean;
};

function toDraft(p: Plan): Draft {
  return {
    nama: p.nama,
    deskripsi: p.deskripsi ?? "",
    features: p.features ?? [],
    max_pegawai: String(p.max_pegawai ?? 0),
    is_active: p.is_active,
  };
}

function PlansContent() {
  const canEdit = useAuthStore((s) => s.isMaster() || s.hasPermission("packages", "update"));
  const [plans, setPlans] = useState<Plan[]>([]);
  const [drafts, setDrafts] = useState<Record<string, Draft>>({});
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState<string | null>(null);
  const [togglingProduct, setTogglingProduct] = useState<string | null>(null);

  const load = useCallback(async () => {
    setLoading(true);
    try {
      const list = (await membershipService.plans()) ?? [];
      setPlans(list);
      setDrafts(Object.fromEntries(list.map((p) => [p.code, toDraft(p)])));
    } catch (error) {
      toast.error(errorMessage(error, "Gagal memuat paket"));
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    load();
  }, [load]);

  const update = (code: string, patch: Partial<Draft>) =>
    setDrafts((d) => ({ ...d, [code]: { ...d[code], ...patch } }));

  const save = async (code: string) => {
    const d = drafts[code];
    const max = Number(d.max_pegawai);
    if (!Number.isInteger(max) || max < 0) {
      toast.error("Maksimal pegawai harus angka ≥ 0 (0 = tanpa batas)");
      return;
    }
    setSaving(code);
    try {
      const res = await membershipService.updatePlan(code, {
        nama: d.nama,
        deskripsi: d.deskripsi,
        features: d.features,
        max_pegawai: max,
        is_active: d.is_active,
      });
      toast.success(res.message ?? "Paket diperbarui");
      await load();
    } catch (error) {
      toast.error(errorMessage(error, "Gagal menyimpan paket"));
    } finally {
      setSaving(null);
    }
  };

  type ProductPatch = Partial<Pick<PlanProduct, "price_idr" | "compare_price_idr" | "badge">>;
  const saveProduct = async (productId: string, patch: ProductPatch) => {
    try {
      await membershipService.updateProduct(productId, patch);
      setPlans((ps) =>
        ps.map((p) => ({
          ...p,
          products: p.products?.map((pr) =>
            pr.product_id === productId ? { ...pr, ...patch } : pr,
          ),
        })),
      );
      toast.success("Produk disimpan");
    } catch (error) {
      toast.error(errorMessage(error, "Gagal menyimpan produk"));
    }
  };
  const saveAmount = (
    pr: PlanProduct,
    field: "price_idr" | "compare_price_idr",
    raw: string,
  ) => {
    const value = Math.max(0, Math.round(Number(raw) || 0));
    if (value === (pr[field] ?? 0)) return;
    void saveProduct(pr.product_id, { [field]: value });
  };

  const toggleProduct = async (productId: string, isActive: boolean) => {
    setTogglingProduct(productId);
    try {
      await membershipService.setProductActive(productId, isActive);
      setPlans((ps) =>
        ps.map((p) => ({
          ...p,
          products: p.products?.map((pr) =>
            pr.product_id === productId ? { ...pr, is_active: isActive } : pr,
          ),
        })),
      );
    } catch (error) {
      toast.error(errorMessage(error, "Gagal mengubah produk"));
    } finally {
      setTogglingProduct(null);
    }
  };

  return (
    <div className="space-y-6">
      <div className="flex flex-col gap-1">
        <h1 className="text-2xl font-bold text-slate-900">Paket Membership</h1>
        <p className="text-sm text-slate-500">
          Fitur dan batas pegawai per paket berlaku langsung untuk semua outlet di paket itu.
          Harga diatur di App Store Connect / Play Console, bukan di sini.
        </p>
      </div>

      {loading ? (
        <div className="py-10 text-center text-sm text-slate-500">Memuat…</div>
      ) : (
        <div className="grid gap-4 lg:grid-cols-3">
          {plans.map((p) => {
            const d = drafts[p.code];
            if (!d) return null;
            return (
              <Card key={p.code} className="flex flex-col gap-4 p-5">
                <div className="flex items-center justify-between">
                  <Badge variant="outline">{p.code}</Badge>
                  <label className="flex items-center gap-2 text-xs text-slate-600">
                    <Checkbox
                      checked={d.is_active}
                      disabled={!canEdit}
                      onCheckedChange={(v) => update(p.code, { is_active: v === true })}
                    />
                    Ditawarkan di app
                  </label>
                </div>
                <div>
                  <Label>Nama</Label>
                  <Input value={d.nama} disabled={!canEdit} onChange={(e) => update(p.code, { nama: e.target.value })} />
                </div>
                <div>
                  <Label>Deskripsi</Label>
                  <Textarea
                    rows={3}
                    value={d.deskripsi}
                    disabled={!canEdit}
                    onChange={(e) => update(p.code, { deskripsi: e.target.value })}
                  />
                </div>
                <div>
                  <Label>Maksimal pegawai (0 = tanpa batas)</Label>
                  <Input
                    type="number"
                    min={0}
                    value={d.max_pegawai}
                    disabled={!canEdit}
                    onChange={(e) => update(p.code, { max_pegawai: e.target.value })}
                  />
                </div>
                <div>
                  <Label>Fitur terbuka</Label>
                  <div className="mt-2 space-y-2">
                    {FEATURE_OPTIONS.map((f) => (
                      <label key={f.value} className="flex items-center gap-2 text-sm text-slate-700">
                        <Checkbox
                          checked={d.features.includes(f.value)}
                          disabled={!canEdit}
                          onCheckedChange={(v) =>
                            update(p.code, {
                              features:
                                v === true
                                  ? [...d.features, f.value]
                                  : d.features.filter((x) => x !== f.value),
                            })
                          }
                        />
                        {f.label}
                      </label>
                    ))}
                  </div>
                </div>
                <div>
                  <Label>Produk & harga Android (IDR)</Label>
                  <p className="mt-1 text-xs text-slate-500">
                    Harga dipakai Duitku & transfer. Harga coret = harga normal; selisihnya tampil sebagai &quot;Hemat&quot;. Harga 0 = tidak dijual.
                  </p>
                  <div className="mt-2 space-y-3">
                    {(p.products ?? []).map((pr) => (
                      <div key={pr.product_id} className="rounded-md border border-slate-200 p-2 text-xs">
                        <div className="flex items-center justify-between gap-2">
                          <span className="font-medium text-slate-700">
                            {pr.duration_months} bulan{pr.bonus_months ? ` + ${pr.bonus_months} bonus` : ""}
                            <span className="ml-1 font-mono font-normal text-slate-400">{pr.product_id.replace("id.piposmart.pro.", "")}</span>
                          </span>
                          <label className="flex items-center gap-1 text-slate-500">
                            Aktif
                            <Checkbox
                              checked={pr.is_active}
                              disabled={!canEdit || togglingProduct === pr.product_id}
                              onCheckedChange={(v) => toggleProduct(pr.product_id, v === true)}
                            />
                          </label>
                        </div>
                        <div className="mt-2 grid grid-cols-3 gap-2">
                          <Input
                            type="number"
                            min={0}
                            className="h-7 text-xs"
                            placeholder="Harga"
                            title="Harga Duitku / transfer manual"
                            defaultValue={pr.price_idr || ""}
                            disabled={!canEdit}
                            onBlur={(e) => saveAmount(pr, "price_idr", e.target.value)}
                          />
                          <Input
                            type="number"
                            min={0}
                            className="h-7 text-xs"
                            placeholder="Harga coret"
                            title="Harga normal sebelum diskon (0 = tanpa harga coret)"
                            defaultValue={pr.compare_price_idr || ""}
                            disabled={!canEdit}
                            onBlur={(e) => saveAmount(pr, "compare_price_idr", e.target.value)}
                          />
                          <select
                            className="h-7 rounded-md border border-slate-200 bg-white px-1 text-xs"
                            value={pr.badge ?? ""}
                            disabled={!canEdit}
                            onChange={(e) =>
                              void saveProduct(pr.product_id, { badge: e.target.value as PlanProduct["badge"] })
                            }
                          >
                            <option value="">Tanpa label</option>
                            <option value="RECOMMENDED">Rekomendasi</option>
                            <option value="BEST_SELLER">Terlaris</option>
                          </select>
                        </div>
                      </div>
                    ))}
                  </div>
                </div>
                {canEdit && (
                  <Button className="mt-auto" onClick={() => save(p.code)} disabled={saving === p.code}>
                    <Save className="mr-2 h-4 w-4" />
                    {saving === p.code ? "Menyimpan…" : "Simpan"}
                  </Button>
                )}
              </Card>
            );
          })}
        </div>
      )}
    </div>
  );
}

export default function PlansPage() {
  return (
    <PermissionGate module="packages" action="read">
      <PlansContent />
    </PermissionGate>
  );
}
