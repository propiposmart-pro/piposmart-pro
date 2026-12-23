"use client";

import { useCallback, useEffect, useState } from "react";
import { toast } from "sonner";
import { format } from "date-fns";

import { Badge } from "@/components/ui/badge";
import { Card } from "@/components/ui/card";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";
import DateRangeFilter, {
  type DateRange,
} from "@/components/shared/date-range-filter";
import PermissionGate from "@/components/shared/permission-gate";
import TableSkeleton from "@/components/shared/table-skeleton";
import {
  membershipService,
  type RevenueReport,
} from "@/services/membership.service";

const rupiah = (n: number) =>
  new Intl.NumberFormat("id-ID", {
    style: "currency",
    currency: "IDR",
    maximumFractionDigits: 0,
  }).format(n);

const monthStart = () => {
  const d = new Date();
  return format(new Date(d.getFullYear(), d.getMonth(), 1), "yyyy-MM-dd");
};

function Stat({
  label,
  value,
  hint,
  tone = "slate",
}: {
  label: string;
  value: string;
  hint?: string;
  tone?: "slate" | "emerald" | "indigo" | "amber" | "rose";
}) {
  const tones: Record<string, string> = {
    slate: "text-slate-900",
    emerald: "text-emerald-700",
    indigo: "text-indigo-700",
    amber: "text-amber-700",
    rose: "text-rose-700",
  };
  return (
    <Card className="p-4 gap-1">
      <p className="text-xs font-medium text-slate-500">{label}</p>
      <p className={`text-xl font-bold tracking-tight ${tones[tone]}`}>
        {value}
      </p>
      {hint && <p className="text-[11px] text-slate-400">{hint}</p>}
    </Card>
  );
}

function RevenueContent() {
  const [range, setRange] = useState<DateRange>({
    start: monthStart(),
    end: format(new Date(), "yyyy-MM-dd"),
  });
  const [data, setData] = useState<RevenueReport | null>(null);
  const [loading, setLoading] = useState(true);

  const load = useCallback(async () => {
    setLoading(true);
    try {
      setData(await membershipService.revenue(range.start, range.end));
    } catch {
      toast.error("Gagal memuat laporan pendapatan");
    } finally {
      setLoading(false);
    }
  }, [range]);

  useEffect(() => {
    load();
  }, [load]);

  return (
    <div className="space-y-5">
      <div className="flex flex-col gap-3 md:flex-row md:items-center md:justify-between">
        <div>
          <h1 className="text-lg font-semibold text-slate-900">
            Pendapatan Membership
          </h1>
          <p className="text-xs text-slate-500">
            Uang masuk dari pembelian membership dan top up saldo, per jalur
            pembayaran.
          </p>
        </div>
        <DateRangeFilter value={range} onChange={setRange} />
      </div>

      <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
        <Stat
          label="Uang masuk tercatat"
          value={rupiah(data?.cash_total ?? 0)}
          hint="Duitku + transfer + top up App Store"
          tone="emerald"
        />
        <Stat
          label="Membership dari saldo"
          value={rupiah(data?.wallet_spent ?? 0)}
          hint={`${data?.wallet_spent_count ?? 0} pembelian · bukan uang baru`}
          tone="indigo"
        />
        <Stat
          label="Saldo owner beredar"
          value={rupiah(data?.wallet_outstanding ?? 0)}
          hint="Total saldo saat ini (belum dipakai)"
          tone="amber"
        />
        <Stat
          label="Refund App Store"
          value={rupiah(data?.refunds ?? 0)}
          hint="Saldo yang ditarik kembali"
          tone="rose"
        />
      </div>

      <Card className="p-0 overflow-hidden">
        <Table>
          <TableHeader>
            <TableRow>
              <TableHead>Jalur pembayaran</TableHead>
              <TableHead className="text-right">Transaksi</TableHead>
              <TableHead className="text-right">Membership</TableHead>
              <TableHead className="text-right">Top up saldo</TableHead>
              <TableHead className="text-right">Total</TableHead>
            </TableRow>
          </TableHeader>
          <TableBody>
            {loading ? (
              <TableSkeleton rows={3} columns={5} />
            ) : (
              (data?.channels ?? []).map((ch) => (
                <TableRow key={ch.channel}>
                  <TableCell className="font-medium text-slate-800">
                    {ch.label}
                    {ch.estimated && (
                      <Badge
                        variant="outline"
                        className="ml-2 border-amber-200 bg-amber-50 text-amber-700 text-[10px]"
                      >
                        estimasi
                      </Badge>
                    )}
                  </TableCell>
                  <TableCell className="text-right tabular-nums">
                    {ch.count}
                  </TableCell>
                  <TableCell className="text-right tabular-nums">
                    {rupiah(ch.membership)}
                  </TableCell>
                  <TableCell className="text-right tabular-nums">
                    {rupiah(ch.topup)}
                  </TableCell>
                  <TableCell className="text-right font-semibold tabular-nums">
                    {rupiah(ch.amount + (ch.estimated ? ch.membership : 0))}
                  </TableCell>
                </TableRow>
              ))
            )}
          </TableBody>
        </Table>
      </Card>

      <p className="text-[11px] leading-relaxed text-slate-400">
        Transfer manual dihitung termasuk kode unik. Top up App Store dihitung
        dari nominal saldo (tanpa bonus). Membership App Store ditandai{" "}
        <span className="font-medium text-amber-600">estimasi</span> karena
        harga Apple dapat berbeda dari harga di admin; angka ini tidak ikut di
        &quot;Uang masuk tercatat&quot;.
      </p>
    </div>
  );
}

export default function MembershipRevenuePage() {
  return (
    <PermissionGate module="subscriptions" action="read">
      <RevenueContent />
    </PermissionGate>
  );
}
