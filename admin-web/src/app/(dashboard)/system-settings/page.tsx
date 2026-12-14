"use client";

import { useCallback, useEffect, useMemo, useState } from "react";
import { useRouter } from "next/navigation";
import { Eye, EyeOff, KeyRound, Loader2, Save, ShieldCheck } from "lucide-react";
import { toast } from "sonner";
import api from "@/lib/api-client";
import { useAuthStore } from "@/store/use-auth-store";
import { Card } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";

type Definition = { key: string; label: string; group: string; help: string; secret: boolean; placeholder?: string };
type Item = { definition: Definition; value: string; source: "db" | "env" | ""; updated_by?: string; updated_at?: string };

export default function SystemSettingsPage() {
  const router = useRouter();
  const { isMaster, _hasHydrated } = useAuthStore();
  const [authorized, setAuthorized] = useState(false);

  useEffect(() => {
    if (!_hasHydrated) return;
    if (!isMaster()) {
      router.replace("/");
      return;
    }
    setAuthorized(true);
  }, [_hasHydrated, isMaster, router]);

  return authorized ? <SystemSettings /> : null;
}

function SystemSettings() {
  const [items, setItems] = useState<Item[]>([]);
  const [draft, setDraft] = useState<Record<string, string>>({});
  const [reveal, setReveal] = useState<Record<string, boolean>>({});
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);

  const load = useCallback(async () => {
    setLoading(true);
    try {
      const { data } = await api.get<{ data: Item[] }>("/system-config");
      setItems(data.data);
      setDraft({});
    } catch {
      toast.error("Pengaturan sistem gagal dimuat.");
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void load();
  }, [load]);

  const groups = useMemo(() => {
    const map = new Map<string, Item[]>();
    for (const item of items) {
      const list = map.get(item.definition.group) ?? [];
      list.push(item);
      map.set(item.definition.group, list);
    }
    return [...map.entries()];
  }, [items]);

  const changed = Object.keys(draft).length;

  async function save() {
    if (!changed) return;
    setSaving(true);
    try {
      await api.put("/system-config", { values: draft });
      toast.success("Pengaturan disimpan. Berlaku dalam 30 detik.");
      await load();
    } catch {
      toast.error("Pengaturan gagal disimpan.");
    } finally {
      setSaving(false);
    }
  }

  return (
    <div className="mx-auto max-w-3xl space-y-5 pb-24">
      <div className="flex items-start gap-3">
        <span className="grid size-11 shrink-0 place-items-center rounded-xl bg-primary/10 text-primary"><ShieldCheck size={22} /></span>
        <div>
          <h1 className="text-xl font-bold tracking-tight text-slate-900">Pengaturan Sistem</h1>
          <p className="text-sm text-slate-500">Nomor CS, grup WhatsApp, dan token layanan. Perubahan berlaku tanpa redeploy. Hanya Master Admin yang bisa membuka halaman ini.</p>
        </div>
      </div>

      {loading ? (
        <div className="flex items-center gap-2 p-6 text-sm text-slate-500"><Loader2 className="size-4 animate-spin" /> Memuat pengaturan…</div>
      ) : groups.map(([group, list]) => (
        <Card key={group} className="space-y-5 p-5">
          <h2 className="text-sm font-bold uppercase tracking-wide text-slate-500">{group}</h2>
          {list.map(({ definition: def, value, source, updated_at }) => {
            const editing = def.key in draft;
            const shown = editing ? draft[def.key] : def.secret ? "" : value;
            return (
              <div key={def.key} className="space-y-1.5">
                <div className="flex flex-wrap items-center gap-2">
                  <Label htmlFor={def.key} className="font-semibold text-slate-800">{def.label}</Label>
                  {def.secret && <KeyRound className="size-3.5 text-slate-400" aria-label="Rahasia" />}
                  {source === "db" && <Badge variant="secondary" className="text-[10px]">Diatur di panel</Badge>}
                  {source === "env" && <Badge variant="outline" className="text-[10px]">Dari .env server</Badge>}
                  {!source && <Badge variant="outline" className="text-[10px] text-slate-400">Belum diisi</Badge>}
                </div>
                <div className="relative">
                  <Input
                    id={def.key}
                    type={def.secret && !reveal[def.key] ? "password" : "text"}
                    autoComplete="off"
                    value={shown}
                    placeholder={def.secret && value ? `${value} (biarkan kosong untuk tetap)` : def.placeholder}
                    onChange={(event) => setDraft((d) => ({ ...d, [def.key]: event.target.value }))}
                    className={def.secret ? "pr-10" : undefined}
                  />
                  {def.secret && (
                    <button type="button" aria-label={reveal[def.key] ? "Sembunyikan" : "Tampilkan"} onClick={() => setReveal((r) => ({ ...r, [def.key]: !r[def.key] }))}
                      className="absolute right-2 top-1/2 -translate-y-1/2 text-slate-400 hover:text-slate-600">
                      {reveal[def.key] ? <EyeOff size={16} /> : <Eye size={16} />}
                    </button>
                  )}
                </div>
                <p className="text-xs text-slate-500">
                  {def.help}
                  {source === "db" && " Kosongkan lalu simpan untuk kembali memakai nilai .env."}
                  {updated_at && source === "db" && ` Diubah ${new Date(updated_at).toLocaleString("id-ID", { dateStyle: "medium", timeStyle: "short" })}.`}
                </p>
                {def.secret && source === "db" && !editing && (
                  <button type="button" className="text-xs font-medium text-primary hover:underline" onClick={() => setDraft((d) => ({ ...d, [def.key]: "" }))}>
                    Hapus dari panel (pakai .env)
                  </button>
                )}
              </div>
            );
          })}
        </Card>
      ))}

      {changed > 0 && (
        <div className="fixed inset-x-0 bottom-4 z-20 mx-auto flex w-fit items-center gap-3 rounded-full bg-slate-900 px-4 py-2 text-sm text-white shadow-lg">
          <span>{changed} perubahan belum disimpan</span>
          <Button size="sm" variant="secondary" onClick={() => setDraft({})} disabled={saving}>Batal</Button>
          <Button size="sm" onClick={save} disabled={saving}>
            {saving ? <Loader2 className="size-4 animate-spin" /> : <Save className="size-4" />} Simpan
          </Button>
        </div>
      )}
    </div>
  );
}
