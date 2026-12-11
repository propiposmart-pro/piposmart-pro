"use client";

import { FormEvent, Fragment, useCallback, useEffect, useRef, useState } from "react";
import { ArrowLeft, Bell, BellOff, Check, CheckCheck, FileText, LockOpen, MessagesSquare, Paperclip, Search, Send, UserRound } from "lucide-react";
import { isAxiosError } from "axios";
import { toast } from "sonner";
import api from "@/lib/api-client";
import { disableSupportPush, enableSupportPush, supportPushEnabled } from "@/lib/support-web-push";
import PermissionGate from "@/components/shared/permission-gate";
import { resolveUploadUrl } from "@/lib/upload-url";

type Conversation = {
  id: number;
  account_id: string;
  account_name?: string;
  last_message?: string;
  updated_at?: string;
  closed: boolean;
  support_unread: number;
  last_message_id: number;
  account_read_id?: number;
  topic?: string;
  sub_topic?: string;
  bot_step?: string;
};
type Message = {
  id: number; from_support: boolean; from_bot?: boolean; options?: string[]; body: string; created_at: string;
  attachment_url?: string; attachment_type?: "image" | "file" | "audio"; attachment_name?: string; attachment_size?: number;
};
type Detail = { conversation: Conversation; messages: Message[]; typing?: boolean };

function fileSize(bytes = 0) {
  if (bytes < 1024) return `${bytes} B`;
  if (bytes < 1024 * 1024) return `${Math.round(bytes / 1024)} KB`;
  return `${(bytes / 1024 / 1024).toFixed(1)} MB`;
}

function Attachment({ message, outgoing }: { message: Message; outgoing: boolean }) {
  const url = resolveUploadUrl(message.attachment_url);
  if (message.attachment_type === "image") {
    return (
      <a href={url} target="_blank" rel="noreferrer" className="block">
        <img src={url} alt={message.attachment_name || "Foto"} className="max-h-72 max-w-full rounded-xl object-cover" />
      </a>
    );
  }
  if (message.attachment_type === "audio") {
    return <audio controls preload="metadata" src={url} className="h-10 max-w-full" />;
  }
  return (
    <a href={url} target="_blank" rel="noreferrer" className={`flex items-center gap-2.5 rounded-xl p-2 ${outgoing ? "bg-white/15" : "bg-slate-100"}`}>
      <span className="grid size-9 shrink-0 place-items-center rounded-lg bg-white text-primary"><FileText size={18} /></span>
      <span className="min-w-0">
        <span className="block truncate text-sm font-semibold">{message.attachment_name || "File"}</span>
        {!!message.attachment_size && <span className={`block text-xs ${outgoing ? "text-white/70" : "text-slate-500"}`}>{fileSize(message.attachment_size)}</span>}
      </span>
    </a>
  );
}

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
  const lastTyping = useRef(0);
  const fileInput = useRef<HTMLInputElement>(null);

  function pingTyping(value: string) {
    const id = selectedRef.current;
    if (!id || !value.trim() || Date.now() - lastTyping.current < 4000) return;
    lastTyping.current = Date.now();
    void api.post(`/support-chat/${id}/typing`).catch(() => undefined);
  }

  async function sendFile(file: File) {
    if (!selected || busy) return;
    setBusy(true);
    try {
      const form = new FormData();
      form.append("file", file);
      const { data } = await api.post<{ url: string; type: string; name: string; size: number }>("/support-chat/upload", form, { headers: { "Content-Type": "multipart/form-data" } });
      await api.post(`/support-chat/${selected}/messages`, {
        body: "", client_id: crypto.randomUUID(),
        attachment_url: data.url, attachment_type: data.type, attachment_name: data.name, attachment_size: data.size,
      });
      followMessages.current = true;
      await refresh();
    } catch (error) {
      const message = isAxiosError<{ message?: string }>(error) ? error.response?.data?.message : undefined;
      setError(message || "Lampiran gagal dikirim. Coba lagi.");
    } finally {
      setBusy(false);
      if (fileInput.current) fileInput.current.value = "";
    }
  }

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
  // Satu baris per pengguna: setiap kunjungan membuat sesi baru, jadi sesi
  // dikelompokkan per akun dan yang terbaru ditampilkan.
  const sessionsByAccount = new Map<string, Conversation[]>();
  for (const thread of threads) {
    const list = sessionsByAccount.get(thread.account_id) ?? [];
    list.push(thread);
    sessionsByAccount.set(thread.account_id, list);
  }
  for (const list of sessionsByAccount.values()) list.sort((a, b) => b.id - a.id);
  const grouped = [...sessionsByAccount.values()].map((list) => ({
    latest: list[0],
    sessions: list,
    // Sesi yang sudah selesai tidak lagi menunggu balasan.
    unread: list.filter((row) => !row.closed).reduce((sum, row) => sum + row.support_unread, 0),
  }));
  const visibleThreads = grouped.filter(({ latest, sessions }) => [readableName(latest), latest.account_id, ...sessions.map((row) => row.last_message)].some((value) => value?.toLowerCase().includes(query)));
  const activeSessions = activeThread ? sessionsByAccount.get(activeThread.account_id) ?? [] : [];
  const sessionLabel = (row: Conversation) => `${row.updated_at ? `${new Date(row.updated_at).toLocaleDateString("id-ID", { day: "numeric", month: "short" })} ${clock(row.updated_at)}` : `#${row.id}`}${row.topic ? ` · ${row.topic}` : ""}${row.closed ? " · Selesai" : " · Terbuka"}`;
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
          <label className="flex items-center gap-2 rounded-xl bg-slate-100 px-3 text-slate-500 focus-within:ring-2 focus-within:ring-primary/30">
            <Search size={17} aria-hidden="true" />
            <input aria-label="Cari percakapan" placeholder="Cari percakapan" value={search} onChange={(event) => setSearch(event.target.value)}
              className="h-10 min-w-0 flex-1 bg-transparent text-sm text-slate-900 outline-none" />
          </label>
        </div>
        <div className="min-h-0 flex-1 overflow-y-auto p-2">
          {!selected && error && <p role="alert" className="p-3 text-sm text-red-800">{error}</p>}
          {loading && <p className="p-3 text-sm text-slate-500">Memuat percakapan…</p>}
          {!loading && visibleThreads.length === 0 && <p className="p-3 text-sm text-slate-500">{query ? "Percakapan tidak ditemukan." : "Belum ada percakapan."}</p>}
          {visibleThreads.map(({ latest: thread, sessions, unread }) => {
            const active = sessions.some((row) => row.id === selected);
            return (
            <button type="button" key={thread.account_id} onClick={() => select(thread.id)} disabled={busy}
              aria-current={active}
              className={`mb-1 flex w-full items-center gap-3 rounded-xl p-2.5 text-left ${active ? "bg-primary/5 ring-1 ring-inset ring-primary/20" : "hover:bg-slate-50"}`}>
              <span className="grid size-10 shrink-0 place-items-center rounded-full bg-primary/10 text-sm font-bold text-primary">{readableName(thread).slice(0, 1).toUpperCase()}</span>
              <span className="min-w-0 flex-1">
                <span className="flex items-center justify-between gap-2">
                  <span className="truncate text-sm font-semibold text-slate-900">{readableName(thread)}</span>
                  {thread.updated_at && <time dateTime={thread.updated_at} className="shrink-0 text-xs text-slate-500">{day(thread.updated_at) === day(new Date().toISOString()) ? clock(thread.updated_at) : new Date(thread.updated_at).toLocaleDateString("id-ID", { day: "numeric", month: "short" })}</time>}
                </span>
                <span className="mt-1 flex items-center justify-between gap-2">
                  <span className="truncate text-xs text-slate-500">{thread.last_message || (thread.closed ? "Percakapan selesai" : `Percakapan #${thread.id}`)}</span>
                  {unread > 0 && <span className="shrink-0 rounded-full bg-primary px-2 py-0.5 text-[11px] font-semibold text-white">{unread}</span>}
                  {!unread && sessions.length > 1 && <span className="shrink-0 text-[11px] text-slate-500">{sessions.length} sesi</span>}
                  {!unread && sessions.length === 1 && thread.closed && <span className="shrink-0 text-[11px] text-slate-500">Selesai</span>}
                </span>
              </span>
            </button>
            );
          })}
          {threads.length >= 50 && <button type="button" className="w-full p-3 text-sm font-medium text-primary" onClick={loadInbox}>Muat percakapan lama</button>}
        </div>
      </aside>

      <div className={`${selected ? "flex" : "hidden lg:flex"} min-h-0 min-w-0 flex-col bg-stone-50`}>
        {selected && (
          <header className="flex shrink-0 items-center justify-between gap-2 border-b border-slate-200 bg-white px-3 py-3 sm:px-4">
            <div className="flex min-w-0 items-center gap-2.5">
              <button type="button" title="Kembali ke inbox" aria-label="Kembali ke inbox" disabled={busy} onClick={() => select(null)} className="grid size-9 shrink-0 place-items-center rounded-full hover:bg-slate-100 lg:hidden"><ArrowLeft size={20} /></button>
              <span className="grid size-9 shrink-0 place-items-center rounded-full bg-primary/10 text-primary"><UserRound size={18} /></span>
              <div className="min-w-0">
                <p className="truncate text-sm font-semibold text-slate-900">{activeThread ? readableName(activeThread) : detail ? readableName(detail.conversation) : "Percakapan"}</p>
                {activeSessions.length > 1 ? (
                  <select aria-label="Pilih sesi" value={selected ?? ""} disabled={busy} onChange={(event) => select(Number(event.target.value))}
                    className="max-w-full truncate rounded-md bg-transparent py-0.5 text-xs text-slate-500 outline-none hover:text-slate-700 focus:ring-2 focus:ring-primary/30">
                    {activeSessions.map((row, index) => (
                      <option key={row.id} value={row.id}>{index === 0 ? "Sesi terbaru" : `Sesi ${activeSessions.length - index}`} · {sessionLabel(row)}</option>
                    ))}
                  </select>
                ) : null}
                <p className={`${activeSessions.length > 1 ? "hidden" : ""} truncate text-xs text-slate-500`}>#{selected}{detail ? detail.conversation.closed ? " · Selesai" : " · Terbuka" : ""}{detail?.conversation.topic ? ` · ${detail.conversation.topic}${detail.conversation.sub_topic ? ` › ${detail.conversation.sub_topic}` : ""}` : ""}</p>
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
            <span className="grid size-14 place-items-center rounded-full bg-primary/10 text-primary"><MessagesSquare size={25} /></span>
            {selected ? (error ? "Pesan belum bisa dimuat." : "Memuat pesan…") : "Pilih percakapan untuk membaca dan membalas pesan."}
          </div>
        ) : (
          <>
            <div ref={scroller} onScroll={(event) => {
              const panel = event.currentTarget;
              followMessages.current = panel.scrollHeight - panel.scrollTop - panel.clientHeight < 72;
            }} className="min-h-0 flex-1 overflow-y-auto overscroll-contain bg-[radial-gradient(#d6d3d1_0.75px,transparent_0.75px)] [background-size:18px_18px] px-3 py-4 sm:px-6">
              <div className="mx-auto flex min-h-full w-full max-w-3xl flex-col justify-end gap-1.5">
                {hasEarlier && detail.messages.length === 50 && <button type="button" className="self-center rounded-full bg-white px-3 py-1.5 text-xs font-medium text-primary shadow-sm" onClick={loadOlder}>Muat pesan lama</button>}
                {messages.map((message, index) => (
                  <Fragment key={message.id}>
                    {(!index || day(messages[index - 1].created_at) !== day(message.created_at)) && (
                      <div className="my-2 self-center rounded-full bg-white/95 px-3 py-1 text-xs font-medium text-slate-600 shadow-sm">{day(message.created_at)}</div>
                    )}
                    <div className={`max-w-[86%] whitespace-pre-wrap break-words px-3 py-2 text-sm leading-relaxed shadow-sm sm:max-w-[72%] ${message.from_bot ? "self-end rounded-2xl rounded-br-sm bg-slate-200 text-slate-700" : message.from_support ? "self-end rounded-2xl rounded-br-sm bg-primary text-white" : "self-start rounded-2xl rounded-bl-sm bg-white text-slate-900"}`}>
                      {message.from_bot && <span className="mb-0.5 block text-[11px] font-semibold text-slate-500">Bot otomatis</span>}
                      {message.attachment_url && <Attachment message={message} outgoing={message.from_support} />}
                      {message.body && <span className={message.attachment_url ? "mt-1.5 block" : ""}>{message.body}</span>}
                      {!!message.options?.length && (
                        <span className="mt-1.5 flex flex-wrap gap-1">
                          {message.options.map((option) => <span key={option} className="rounded-full bg-white px-2 py-0.5 text-[11px] text-slate-600">{option}</span>)}
                        </span>
                      )}
                      <span className={`mt-0.5 flex items-center justify-end gap-1 text-[11px] ${message.from_support && !message.from_bot ? "text-white/75" : "text-slate-500"}`}>
                        <time dateTime={message.created_at}>{clock(message.created_at)}</time>
                        {message.from_support && !message.from_bot && (message.id <= (detail.conversation.account_read_id ?? 0)
                          ? <CheckCheck size={14} className="text-sky-200" aria-label="Dibaca" />
                          : <Check size={14} aria-label="Terkirim" />)}
                      </span>
                    </div>
                  </Fragment>
                ))}
                {detail.typing && (
                  <div className="self-start rounded-2xl rounded-bl-sm bg-white px-3 py-2 text-xs italic text-slate-500 shadow-sm">Pengguna sedang mengetik…</div>
                )}
              </div>
            </div>
            {detail.conversation.closed ? (
              <div className="flex shrink-0 flex-wrap items-center justify-center gap-2 border-t border-slate-200 bg-white px-4 py-3 text-sm text-slate-600">
                <span>Percakapan selesai</span>
                <PermissionGate module="support-chat" action="update">
                  <button type="button" onClick={reopen} disabled={busy} className="flex items-center gap-1.5 rounded-full border border-slate-200 px-3 py-1.5 font-medium text-primary hover:bg-primary/5 disabled:opacity-50">
                    <LockOpen size={15} aria-hidden="true" /> Buka kembali
                  </button>
                </PermissionGate>
              </div>
            ) : (
              <PermissionGate module="support-chat" action="update">
                <form className="flex shrink-0 items-end gap-2 border-t border-slate-200 bg-white px-3 py-2.5 sm:px-4" onSubmit={send}>
                  <input ref={fileInput} type="file" hidden accept="image/*,.pdf,.doc,.docx,.xls,.xlsx,.csv,.txt,.zip,.m4a,.mp3,.wav,.ogg"
                    onChange={(event) => { const file = event.target.files?.[0]; if (file) void sendFile(file); }} />
                  <button type="button" title="Lampirkan file" aria-label="Lampirkan file" disabled={busy} onClick={() => fileInput.current?.click()}
                    className="grid size-11 shrink-0 place-items-center rounded-full text-primary hover:bg-primary/10 disabled:opacity-50">
                    <Paperclip size={19} />
                  </button>
                  <textarea aria-label="Balasan" placeholder="Tulis balasan…" maxLength={2000} rows={1} value={body} onChange={(event) => { setBody(event.target.value); pingTyping(event.target.value); }}
                    onKeyDown={(event) => {
                      if (event.key === "Enter" && !event.shiftKey && !event.nativeEvent.isComposing && window.matchMedia("(pointer: fine)").matches) {
                        event.preventDefault();
                        event.currentTarget.form?.requestSubmit();
                      }
                    }}
                    className="min-h-11 min-w-0 flex-1 resize-none rounded-2xl bg-slate-100 px-4 py-2.5 text-sm leading-6 text-slate-900 outline-none focus:ring-2 focus:ring-primary/30 [field-sizing:content] max-h-32" />
                  <button type="submit" title="Kirim balasan" aria-label="Kirim balasan" disabled={busy || !body.trim()} className="grid size-11 shrink-0 place-items-center rounded-full bg-primary text-white hover:bg-primary/90 disabled:bg-slate-200 disabled:text-slate-500">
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
