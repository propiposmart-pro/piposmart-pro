/* global firebase, importScripts */
self.addEventListener("notificationclick", (event) => {
  const id = event.notification.data?.conversationId;
  if (!id || !/^\d+$/.test(id)) return;
  event.stopImmediatePropagation();
  event.notification.close();
  event.waitUntil(self.clients.openWindow(`/support-chat?conversation=${id}`));
});

importScripts(
  "https://www.gstatic.com/firebasejs/12.0.0/firebase-app-compat.js",
  "https://www.gstatic.com/firebasejs/12.0.0/firebase-messaging-compat.js"
);

firebase.initializeApp(Object.fromEntries(new URL(self.location.href).searchParams));
firebase.messaging().onBackgroundMessage(({ data }) => {
  if (data?.type !== "support_chat") return;
  return self.registration.showNotification("Chat CS Piposmart Pro", {
    body: "Ada pesan baru dari pengguna.",
    data: { conversationId: data.conversation_id },
    tag: `support-chat-${data.conversation_id}`,
  });
});
