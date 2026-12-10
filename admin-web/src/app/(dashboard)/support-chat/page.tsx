"use client";

import { FormEvent, Fragment, useCallback, useEffect, useRef, useState } from "react";
import { ArrowLeft, Bell, BellOff, Check, LockOpen, MessagesSquare, Search, Send, UserRound } from "lucide-react";
import { isAxiosError } from "axios";
import { toast } from "sonner";
import api from "@/lib/api-client";
import { disableSupportPush, enableSupportPush, supportPushEnabled } from "@/lib/support-web-push";
import PermissionGate from "@/components/shared/permission-gate";

type Conversation = {
  id: number;
  account_id: string;
  account_name?: string;
  last_message?: string;
  updated_at?: string;
  closed: boolean;
  support_unread: number;
  last_message_id: number;
};
type Message = { id: number; from_support: boolean; body: string; created_at: string };
type Detail = { conversation: Conversation; messages: Message[] };

export default function SupportChatPage() {
  return <PermissionGate module="support-chat" action="read"><Inbox /></PermissionGate>;
}

function Inbox() {
  const [threads, setThreads] = useState<Conversation[]>([]);
  const [selected, setSelected] = useState<number | null>(null);
  const [detail, setDetail] = useState<Detail | null>(null);
  const [older, setOlder] = useState<Message[]>([]);
  const [body, setBody] = useState("");
  const [error, setError] = useState("");
  const [pushStatus, setPushStatus] = useState("");
  const [pushEnabled, setPushEnabled] = useState(false);
  const [pushBusy, setPushBusy] = useState(false);
  const [search, setSearch] = useState("");
  const [busy, setBusy] = useState(false);
  const [loading, setLoading] = useState(true);
  const [hasEarlier, setHasEarlier] = useState(false);
  const selectedRef = useRef<number | null>(null);
  const request = useRef(0);
  const scroller = useRef<HTMLDivElement>(null);
  const followMessages = useRef(true);
  const inboxCursor = useRef(0);
  const pendingSend = useRef<{ body: string; id: string } | null>(null);

  const refresh = useCallback(async () => {
    const ticket = ++request.current;
    const id = selectedRef.current;
    try {
      const [{ data: inbox }, thread] = await Promise.all([
        api.get<Conversation[]>("/support-chat"),
        id ? api.get<Detail>(`/support-chat/${id}/messages`).catch(() => null) : null,
      ]);
      if (ticket !== request.current) return;
      setThreads((existing) => {
        const oldest = inbox.at(-1)?.last_message_id ?? 0;
        const ids = new Set(inbox.map((row) => row.id));
        return [...inbox, ...existing.filter((row) => row.last_message_id < oldest && !ids.has(row.id))];
      });
      if (!inboxCursor.current) inboxCursor.current = inbox.at(-1)?.last_message_id ?? 0;
      if (id && !thread) {
        setError("Percakapan tidak dapat dibuka.");
        return;
      }
      setDetail(thread?.data ?? null);
      setError("");
      const latest = thread?.data.messages[0]?.id;
      if (latest && thread.data.conversation.support_unread > 0 && document.visibilityState === "visible") {
        await api.post(`/support-chat/${id}/read`, { through: latest });
        if (ticket === request.current) {
          setThreads((rows) => rows.map((row) => row.id === id && row.last_message_id <= latest
            ? { ...row, support_unread: 0 } : row));
        }
      }
    } catch {
      if (ticket === request.current) setError("Chat CS gagal dimuat.");
    } finally {
      if (ticket === request.current) setLoading(false);
    }
  }, []);

  const select = useCallback((id: number | null) => {
    selectedRef.current = id;
    followMessages.current = true;
    setSelected(id);
    setDetail(null);
    setOlder([]);
    setHasEarlier(true);
    setBody("");
    pendingSend.current = null;
    void refresh();
  }, [refresh]);

  useEffect(() => {
    const raw = new URLSearchParams(window.location.search).get("conversation");
    const id = Number(raw);
    if (id > 0 && Number.isSafeInteger(id)) select(id);
    setPushEnabled(supportPushEnabled());
    void refresh();
    const interval = window.setInterval(refresh, 12000);
    document.addEventListener("visibilitychange", refresh);
    window.addEventListener("support-chat-updated", refresh);
    const connection = { stopped: false, retry: 0, socket: null as WebSocket | null };
    async function connect() {
      try {
        const { data } = await api.post<{ ticket: string }>("/support-chat/live-ticket");
        if (connection.stopped) return;
        const url = new URL(process.env.NEXT_PUBLIC_API_URL || "/api/v1", window.location.origin);
        url.protocol = url.protocol === "https:" ? "wss:" : "ws:";
        url.pathname = `${url.pathname.replace(/\/$/, "")}/support-chat/staff-live`;
        url.searchParams.set("ticket", data.ticket);
        const socket = new WebSocket(url);
        connection.socket = socket;
        socket.onmessage = () => void refresh();
        socket.onclose = () => {
          if (!connection.stopped) connection.retry = window.setTimeout(connect, 10000);
        };
      } catch {
        if (!connection.stopped) connection.retry = window.setTimeout(connect, 15000);
      }
    }
    void connect();
    return () => {
      connection.stopped = true;
      request.current++;
      connection.socket?.close();
      window.clearInterval(interval);
      window.clearTimeout(connection.retry);
      document.removeEventListener("visibilitychange", refresh);
      window.removeEventListener("support-chat-updated", refresh);
    };
  }, [refresh, select]);

  const newest = detail?.messages[0]?.id;
  useEffect(() => {
    const panel = scroller.current;
    if (panel && followMessages.current) panel.scrollTop = panel.scrollHeight;
  }, [newest, selected]);

  async function send(event: FormEvent) {
    event.preventDefault();
    if (!selected || !body.trim() || busy) return;
    if (pendingSend.current?.body !== body) pendingSend.current = { body, id: crypto.randomUUID() };
    setBusy(true);
    try {
      await api.post(`/support-chat/${selected}/messages`, { body, client_id: pendingSend.current.id });
      followMessages.current = true;
      pendingSend.current = null;
      setBody("");
      await refresh();
    } catch {
      setError("Balasan gagal dikirim. Coba lagi.");
    } finally {
      setBusy(false);
    }
  }

  async function close() {
    if (!selected || busy) return;
    setBusy(true);
    try {
      await api.post(`/support-chat/${selected}/close`);
      await refresh();
    } catch {
      setError("Percakapan gagal ditutup.");
    } finally {
      setBusy(false);
    }
  }

  async function reopen() {
    if (!selected || busy) return;
    setBusy(true);
    try {
      await api.post(`/support-chat/${selected}/reopen`);
      await refresh();
    } catch (error) {
      const active = isAxiosError<{ active_conversation_id?: number }>(error) && error.response?.status === 409
        ? error.response.data.active_conversation_id : undefined;
      if (active) {
        select(active);
        toast.info("Membuka percakapan yang masih aktif.");
      } else {
        setError("Chat gagal dibuka kembali. Coba lagi.");
      }
    } finally {
      setBusy(false);
    }
  }

  async function loadOlder() {
    const before = older.at(-1)?.id ?? detail?.messages.at(-1)?.id;
    if (!selected || !before) return;
    try {
      const { data } = await api.get<Detail>(`/support-chat/${selected}/messages`, { params: { before } });
      if (selectedRef.current !== selected) return;
      setHasEarlier(data.messages.length === 50);
      setOlder((rows) => [...new Map([...rows, ...data.messages].map((row) => [row.id, row])).values()]);
    } catch {
      setError("Riwayat pesan gagal dimuat.");
    }
  }

  async function loadInbox() {
    if (!inboxCursor.current) return;
    try {
      const { data } = await api.get<Conversation[]>("/support-chat", { params: { before: inboxCursor.current } });
      inboxCursor.current = data.at(-1)?.last_message_id ?? 0;
      setThreads((rows) => [...new Map([...data, ...rows].map((row) => [row.id, row])).values()]
        .sort((a, b) => b.last_message_id - a.last_message_id));
    } catch {
      setError("Riwayat percakapan gagal dimuat.");
    }
  }

  async function togglePush() {
    setPushBusy(true);
    try {
      if (pushEnabled) {
        await disableSupportPush();
        setPushEnabled(false);
      } else {
        await enableSupportPush();
        setPushEnabled(true);
      }
      setPushStatus("");
    } catch (error) {
      setPushStatus(error instanceof Error ? error.message : "Notifikasi browser gagal diatur.");
    } finally {
      setPushBusy(false);
    }
  }

  const messages = [...new Map([...older, ...(detail?.messages ?? [])].map((row) => [row.id, row])).values()]
    .sort((a, b) => a.id - b.id);

  const activeThread = threads.find((thread) => thread.id === selected);
  const readableName = (thread: Conversation) => thread.account_name?.trim() || `Akun #${thread.account_id}`;
  const clock = (value: string) => new Date(value).toLocaleTimeString("id-ID", { hour: "2-digit", minute: "2-digit" });
  const day = (value: string) => new Date(value).toLocaleDateString("id-ID", { day: "numeric", month: "long", year: "numeric" });
  const query = search.trim().toLowerCase();
  const visibleThreads = threads.filter((thread) => [readableName(thread), thread.account_id, thread.last_message].some((value) => value?.toLowerCase().includes(query)));
  const pushLabel = pushEnabled ? "Matikan notifikasi browser" : "Aktifkan notifikasi browser";

  return (
    <section className="relative grid h-[calc(100dvh-6.5rem)] min-h-80 overflow-hidden rounded-2xl border border-slate-200 bg-white shadow-sm sm:h-[calc(100dvh-7rem)] lg:grid-cols-[minmax(16rem,20rem)_minmax(0,1fr)]">
      <aside className={`${selected ? "hidden lg:flex" : "flex"} min-h-0 flex-col border-slate-200 lg:border-r`} aria-label="Daftar percakapan">
        <div className="border-b border-slate-100 px-4 pb-3 pt-4">
          <div className="mb-3 flex items-center justify-between gap-3">
            <h1 className="text-xl font-bold tracking-tight text-slate-900">Chat CS</h1>
            <button type="button" title={pushLabel} aria-label={pushLabel} aria-pressed={pushEnabled} onClick={togglePush} disabled={pushBusy}
              className="grid size-9 place-items-center rounded-full bg-slate-100 text-slate-600 hover:bg-slate-200 disabled:opacity-50">
              {pushEnabled ? <Bell size={17} /> : <BellOff size={17} />}
            </button>
          </div>
          <label className="flex items-center gap-2 rounded-xl bg-slate-100 px-3 text-slate-500 focus-within:ring-2 focus-within:ring-orange-200">
            <Search size={17} aria-hidden="true" />
            <input aria-label="Cari percakapan" placeholder="Cari percakapan" value={search} onChange={(event) => setSearch(event.target.value)}
              className="h-10 min-w-0 flex-1 bg-transparent text-sm text-slate-900 outline-none" />
          </label>
        </div>
        <div className="min-h-0 flex-1 overflow-y-auto p-2">
          {!selected && error && <p role="alert" className="p-3 text-sm text-red-800">{error}</p>}
          {loading && <p className="p-3 text-sm text-slate-500">Memuat percakapan…</p>}
          {!loading && visibleThreads.length === 0 && <p className="p-3 text-sm text-slate-500">{query ? "Percakapan tidak ditemukan." : "Belum ada percakapan."}</p>}
          {visibleThreads.map((thread) => (
            <button type="button" key={thread.id} onClick={() => select(thread.id)} disabled={busy}
              aria-current={selected === thread.id}
              className={`mb-1 flex w-full items-center gap-3 rounded-xl p-2.5 text-left ${selected === thread.id ? "bg-orange-50 ring-1 ring-inset ring-orange-100" : "hover:bg-slate-50"}`}>
              <span className="grid size-10 shrink-0 place-items-center rounded-full bg-orange-100 text-sm font-bold text-orange-800">{readableName(thread).slice(0, 1).toUpperCase()}</span>
              <span className="min-w-0 flex-1">
                <span className="flex items-center justify-between gap-2">
                  <span className="truncate text-sm font-semibold text-slate-900">{readableName(thread)}</span>
                  {thread.updated_at && <time dateTime={thread.updated_at} className="shrink-0 text-xs text-slate-500">{day(thread.updated_at) === day(new Date().toISOString()) ? clock(thread.updated_at) : new Date(thread.updated_at).toLocaleDateString("id-ID", { day: "numeric", month: "short" })}</time>}
                </span>
                <span className="mt-1 flex items-center justify-between gap-2">
                  <span className="truncate text-xs text-slate-500">{thread.last_message || (thread.closed ? "Percakapan selesai" : `Percakapan #${thread.id}`)}</span>
                  {thread.support_unread > 0 && <span className="shrink-0 rounded-full bg-orange-700 px-2 py-0.5 text-[11px] font-semibold text-white">{thread.support_unread}</span>}
                  {thread.closed && !thread.support_unread && <span className="shrink-0 text-[11px] text-slate-500">Selesai</span>}
                </span>
              </span>
            </button>
          ))}
          {threads.length >= 50 && <button type="button" className="w-full p-3 text-sm font-medium text-orange-800" onClick={loadInbox}>Muat percakapan lama</button>}
        </div>
      </aside>

      <div className={`${selected ? "flex" : "hidden lg:flex"} min-h-0 min-w-0 flex-col bg-stone-50`}>
        {selected && (
          <header className="flex shrink-0 items-center justify-between gap-2 border-b border-slate-200 bg-white px-3 py-3 sm:px-4">
            <div className="flex min-w-0 items-center gap-2.5">
              <button type="button" title="Kembali ke inbox" aria-label="Kembali ke inbox" disabled={busy} onClick={() => select(null)} className="grid size-9 shrink-0 place-items-center rounded-full hover:bg-slate-100 lg:hidden"><ArrowLeft size={20} /></button>
              <span className="grid size-9 shrink-0 place-items-center rounded-full bg-orange-100 text-orange-800"><UserRound size={18} /></span>
              <div className="min-w-0">
                <p className="truncate text-sm font-semibold text-slate-900">{activeThread ? readableName(activeThread) : detail ? readableName(detail.conversation) : "Percakapan"}</p>
                <p className="truncate text-xs text-slate-500">#{selected}{detail ? detail.conversation.closed ? " · Selesai" : " · Terbuka" : ""}</p>
              </div>
            </div>
            {detail && !detail.conversation.closed && (
              <PermissionGate module="support-chat" action="update">
                <button type="button" onClick={close} disabled={busy} className="flex shrink-0 items-center gap-1.5 rounded-full border border-slate-200 px-2.5 py-1.5 text-xs font-medium text-slate-700 hover:bg-slate-50 sm:px-3">
                  <Check size={15} aria-hidden="true" /> <span className="hidden sm:inline">Tandai</span> Selesai
                </button>
              </PermissionGate>
            )}
          </header>
        )}
        {error && <p role="alert" className="border-b border-red-100 bg-red-50 px-4 py-2 text-sm text-red-800">{error}</p>}
        {!detail ? (
          <div className="grid flex-1 place-content-center justify-items-center gap-3 p-6 text-center text-sm text-slate-500">
            <span className="grid size-14 place-items-center rounded-full bg-orange-100 text-orange-800"><MessagesSquare size={25} /></span>
            {selected ? (error ? "Pesan belum bisa dimuat." : "Memuat pesan…") : "Pilih percakapan untuk membaca dan membalas pesan."}
          </div>
        ) : (
          <>
            <div ref={scroller} onScroll={(event) => {
              const panel = event.currentTarget;
              followMessages.current = panel.scrollHeight - panel.scrollTop - panel.clientHeight < 72;
            }} className="min-h-0 flex-1 overflow-y-auto overscroll-contain bg-[radial-gradient(#d6d3d1_0.75px,transparent_0.75px)] [background-size:18px_18px] px-3 py-4 sm:px-6">
              <div className="mx-auto flex min-h-full w-full max-w-3xl flex-col justify-end gap-1.5">
                {hasEarlier && detail.messages.length === 50 && <button type="button" className="self-center rounded-full bg-white px-3 py-1.5 text-xs font-medium text-orange-800 shadow-sm" onClick={loadOlder}>Muat pesan lama</button>}
                {messages.map((message, index) => (
                  <Fragment key={message.id}>
                    {(!index || day(messages[index - 1].created_at) !== day(message.created_at)) && (
                      <div className="my-2 self-center rounded-full bg-white/95 px-3 py-1 text-xs font-medium text-slate-600 shadow-sm">{day(message.created_at)}</div>
                    )}
                    <div className={`max-w-[86%] whitespace-pre-wrap break-words px-3 py-2 text-sm leading-relaxed text-slate-900 shadow-sm sm:max-w-[72%] ${message.from_support ? "self-end rounded-2xl rounded-br-sm bg-orange-100" : "self-start rounded-2xl rounded-bl-sm bg-white"}`}>
                      {message.body}
                      <time className="ml-2 block text-right text-[11px] text-slate-600" dateTime={message.created_at}>{clock(message.created_at)}</time>
                    </div>
                  </Fragment>
                ))}
              </div>
            </div>
            {detail.conversation.closed ? (
              <div className="flex shrink-0 flex-wrap items-center justify-center gap-2 border-t border-slate-200 bg-white px-4 py-3 text-sm text-slate-600">
                <span>Percakapan selesai</span>
                <PermissionGate module="support-chat" action="update">
                  <button type="button" onClick={reopen} disabled={busy} className="flex items-center gap-1.5 rounded-full border border-slate-200 px-3 py-1.5 font-medium text-orange-800 hover:bg-orange-50 disabled:opacity-50">
                    <LockOpen size={15} aria-hidden="true" /> Buka kembali
                  </button>
                </PermissionGate>
              </div>
            ) : (
              <PermissionGate module="support-chat" action="update">
                <form className="flex shrink-0 items-end gap-2 border-t border-slate-200 bg-white px-3 py-2.5 sm:px-4" onSubmit={send}>
                  <textarea aria-label="Balasan" placeholder="Tulis balasan…" maxLength={2000} rows={1} value={body} onChange={(event) => setBody(event.target.value)}
                    onKeyDown={(event) => {
                      if (event.key === "Enter" && !event.shiftKey && !event.nativeEvent.isComposing && window.matchMedia("(pointer: fine)").matches) {
                        event.preventDefault();
                        event.currentTarget.form?.requestSubmit();
                      }
                    }}
                    className="min-h-11 min-w-0 flex-1 resize-none rounded-2xl bg-slate-100 px-4 py-2.5 text-sm leading-6 text-slate-900 outline-none focus:ring-2 focus:ring-orange-200 [field-sizing:content] max-h-32" />
                  <button type="submit" title="Kirim balasan" aria-label="Kirim balasan" disabled={busy || !body.trim()} className="grid size-11 shrink-0 place-items-center rounded-full bg-orange-700 text-white hover:bg-orange-800 disabled:bg-slate-200 disabled:text-slate-500">
                    <Send size={19} />
                  </button>
                </form>
              </PermissionGate>
            )}
          </>
        )}
      </div>
      {pushStatus && <p role="status" className="absolute inset-x-3 bottom-3 rounded-xl bg-slate-900 px-4 py-2.5 text-sm text-white shadow-lg lg:inset-x-auto lg:left-3 lg:max-w-72">{pushStatus}</p>}
    </section>
  );
}
