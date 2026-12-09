"use client";

import { FormEvent, useCallback, useEffect, useRef, useState } from "react";
import api from "@/lib/api-client";
import { disableSupportPush, enableSupportPush, supportPushEnabled } from "@/lib/support-web-push";
import PermissionGate from "@/components/shared/permission-gate";

type Conversation = {
  id: number;
  account_id: string;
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
  const [busy, setBusy] = useState(false);
  const [loading, setLoading] = useState(true);
  const [hasEarlier, setHasEarlier] = useState(false);
  const selectedRef = useRef<number | null>(null);
  const request = useRef(0);
  const bottom = useRef<HTMLDivElement>(null);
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
        return [...inbox, ...existing.filter((row) => row.last_message_id < oldest)];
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

  const select = useCallback((id: number) => {
    selectedRef.current = id;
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
  useEffect(() => { bottom.current?.scrollIntoView({ block: "nearest" }); }, [newest, selected]);

  async function send(event: FormEvent) {
    event.preventDefault();
    if (!selected || !body.trim() || busy) return;
    if (pendingSend.current?.body !== body) pendingSend.current = { body, id: crypto.randomUUID() };
    setBusy(true);
    try {
      await api.post(`/support-chat/${selected}/messages`, { body, client_id: pendingSend.current.id });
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
    }
  }

  const messages = [...new Map([...older, ...(detail?.messages ?? [])].map((row) => [row.id, row])).values()]
    .sort((a, b) => a.id - b.id);

  return (
    <section className="space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <h1 className="text-2xl font-semibold">Chat CS</h1>
        <button className="rounded-md border px-3 py-2 text-sm" onClick={togglePush}>
          {pushEnabled ? "Matikan notifikasi browser" : "Aktifkan notifikasi browser"}
        </button>
      </div>
      {pushStatus && <p role="status" className="text-sm text-muted-foreground">{pushStatus}</p>}
      {error && <p role="alert" className="text-sm text-destructive">{error}</p>}
      <div className="grid min-h-[32rem] overflow-hidden rounded-xl border bg-card md:grid-cols-[16rem_1fr]">
        <aside className="max-h-60 overflow-y-auto border-b md:max-h-[70vh] md:border-b-0 md:border-r" aria-label="Percakapan">
          {loading && <p className="p-4 text-sm">Memuat percakapan…</p>}
          {!loading && threads.length === 0 && <p className="p-4 text-sm">Belum ada percakapan.</p>}
          {threads.map((thread) => (
            <button key={thread.id} onClick={() => select(thread.id)} disabled={busy}
              aria-current={selected === thread.id}
              className={`block w-full border-b p-4 text-left hover:bg-muted ${selected === thread.id ? "bg-muted" : ""}`}>
              <span className="block text-sm font-medium">{thread.account_id}</span>
              <span className="text-xs text-muted-foreground">#{thread.id} · {thread.closed ? "Selesai" : "Terbuka"}</span>
              {thread.support_unread > 0 && <span className="float-right rounded-full bg-primary px-2 text-xs text-primary-foreground">{thread.support_unread}</span>}
            </button>
          ))}
          {threads.length >= 50 && <button className="w-full p-3 text-sm underline" onClick={loadInbox}>Muat percakapan lama</button>}
        </aside>
        {!detail ? <p className="p-6 text-sm text-muted-foreground">{selected ? "Memuat pesan…" : "Pilih percakapan."}</p> : (
          <div className="flex min-w-0 flex-col">
            <header className="flex items-center justify-between gap-3 border-b p-4">
              <div><p className="font-medium">{detail.conversation.account_id}</p><p className="text-xs text-muted-foreground">Percakapan #{detail.conversation.id}</p></div>
              {detail.conversation.closed ? <span className="text-sm">Selesai</span> :
                <PermissionGate module="support-chat" action="update">
                  <button className="rounded-md border px-3 py-1 text-sm" onClick={close} disabled={busy}>Tandai selesai</button>
                </PermissionGate>}
            </header>
            <div className="flex max-h-[52vh] min-h-60 flex-col gap-3 overflow-y-auto p-4">
              {hasEarlier && detail.messages.length === 50 && <button className="text-sm underline" onClick={loadOlder}>Muat pesan lama</button>}
              {messages.map((message) => (
                <div key={message.id} className={`max-w-[85%] whitespace-pre-wrap break-words rounded-lg p-3 text-sm ${message.from_support ? "self-end bg-primary text-primary-foreground" : "self-start bg-muted"}`}>
                  {message.body}
                  <time className="mt-1 block text-xs opacity-70" dateTime={message.created_at}>{new Date(message.created_at).toLocaleString("id-ID", { dateStyle: "short", timeStyle: "short" })}</time>
                </div>
              ))}
              <div ref={bottom} />
            </div>
            {!detail.conversation.closed && (
              <PermissionGate module="support-chat" action="update">
                <form className="mt-auto flex gap-2 border-t p-4" onSubmit={send}>
                  <textarea className="min-w-0 flex-1 rounded-md border bg-background p-2 text-sm" aria-label="Balasan" placeholder="Tulis balasan…" maxLength={2000} rows={2} value={body} onChange={(event) => setBody(event.target.value)} />
                  <button disabled={busy || !body.trim()} className="self-end rounded-md bg-primary px-4 py-2 text-sm text-primary-foreground disabled:opacity-50">Kirim</button>
                </form>
              </PermissionGate>
            )}
          </div>
        )}
      </div>
    </section>
  );
}
