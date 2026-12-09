import { getApps, initializeApp } from "@firebase/app";
import { deleteToken, getMessaging, getToken, isSupported, onMessage } from "@firebase/messaging";
import api from "@/lib/api-client";

const config = {
  apiKey: process.env.NEXT_PUBLIC_FIREBASE_API_KEY,
  projectId: process.env.NEXT_PUBLIC_FIREBASE_PROJECT_ID,
  messagingSenderId: process.env.NEXT_PUBLIC_FIREBASE_MESSAGING_SENDER_ID,
  appId: process.env.NEXT_PUBLIC_FIREBASE_APP_ID,
};
const vapidKey = process.env.NEXT_PUBLIC_FIREBASE_VAPID_KEY;
const storageKey = "support-chat-push-token";

function supportMessaging() {
  const app = getApps().find(({ name }) => name === "support-chat") ??
    initializeApp(config, "support-chat");
  return getMessaging(app);
}

export async function enableSupportPush() {
  if (!vapidKey || Object.values(config).some((value) => !value)) {
    throw new Error("Konfigurasi Firebase Web Push belum lengkap.");
  }
  if (!(await isSupported())) throw new Error("Browser ini tidak mendukung push.");
  if ((await Notification.requestPermission()) !== "granted") {
    throw new Error("Izin notifikasi browser belum diberikan.");
  }
  const query = new URLSearchParams(Object.entries(config).map(([key, value]) => [key, value!]));
  const registration = await navigator.serviceWorker.register(
    `/support-chat-sw.js?${query}`, { scope: "/support-chat-push/" },
  );
  if (!registration.active) {
    const worker = registration.installing ?? registration.waiting;
    if (worker) await new Promise<void>((resolve, reject) => {
      const changed = () => {
        if (worker.state === "activated") resolve();
        if (worker.state === "redundant") reject(new Error("Service worker gagal aktif."));
      };
      worker.addEventListener("statechange", changed);
      changed();
    });
  }
  const messaging = supportMessaging();
  const token = await getToken(messaging, { vapidKey, serviceWorkerRegistration: registration });
  await api.post("/support-chat/push-token", { token });
  localStorage.setItem(storageKey, token);
  window.dispatchEvent(new Event("support-push-preference"));
}

export async function listenForSupportPush() {
  if (!supportPushEnabled() || !vapidKey || Object.values(config).some((value) => !value) ||
      !(await isSupported()) || Notification.permission !== "granted") return;
  const registration = await navigator.serviceWorker.getRegistration("/support-chat-push/");
  if (!registration) return;
  return onMessage(supportMessaging(), ({ data }) => {
    const id = data?.conversation_id;
    if (data?.type !== "support_chat" || !id || !/^\d+$/.test(id) || !supportPushEnabled()) return;
    if (window.location.pathname === "/support-chat" && document.visibilityState === "visible") {
      window.dispatchEvent(new Event("support-chat-updated"));
      return;
    }
    if (document.visibilityState === "visible") {
      void registration.showNotification("Chat CS Piposmart Pro", {
        body: "Ada pesan baru dari pengguna.",
        data: { conversationId: id },
        tag: `support-chat-${id}`,
      }).catch(() => undefined);
    }
  });
}

export async function disableSupportPush() {
  const token = localStorage.getItem(storageKey);
  if (!token) return;
  await api.delete("/support-chat/push-token", { data: { token } });
  localStorage.removeItem(storageKey);
  window.dispatchEvent(new Event("support-push-preference"));
  const app = getApps().find(({ name }) => name === "support-chat");
  if (app) await deleteToken(getMessaging(app));
}

export function supportPushEnabled() {
  return Boolean(localStorage.getItem(storageKey));
}
