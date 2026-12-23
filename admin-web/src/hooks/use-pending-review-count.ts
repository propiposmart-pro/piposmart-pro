"use client";

import { useEffect, useState } from "react";
import { membershipService } from "@/services/membership.service";

/** Jumlah bukti transfer yang menunggu verifikasi; diperbarui tiap menit. */
export function usePendingReviewCount(enabled: boolean) {
  const [count, setCount] = useState(0);

  useEffect(() => {
    if (!enabled) return;
    let alive = true;
    const load = async () => {
      try {
        const res = await membershipService.listOrders("status=WAITING_REVIEW&limit=1");
        if (alive) setCount(res?.total ?? 0);
      } catch {
        // Diam saja: badge hanya penanda, bukan bagian penting halaman.
      }
    };
    load();
    const timer = setInterval(load, 60_000);
    const onFocus = () => load();
    window.addEventListener("focus", onFocus);
    return () => {
      alive = false;
      clearInterval(timer);
      window.removeEventListener("focus", onFocus);
    };
  }, [enabled]);

  return count;
}
