// Firebase Cloud Messaging web service worker.
// Loaded automatically by firebase-messaging at /firebase-messaging-sw.js.
//
// Fill in the config below with your Firebase web-app credentials before
// enabling web push. Without these, the SW registers but never receives messages.

importScripts("https://www.gstatic.com/firebasejs/10.13.2/firebase-app-compat.js");
importScripts("https://www.gstatic.com/firebasejs/10.13.2/firebase-messaging-compat.js");

firebase.initializeApp({
  apiKey: "REPLACE_ME",
  authDomain: "REPLACE_ME.firebaseapp.com",
  projectId: "REPLACE_ME",
  messagingSenderId: "REPLACE_ME",
  appId: "REPLACE_ME",
});

const messaging = firebase.messaging();

messaging.onBackgroundMessage((payload) => {
  const { title, body } = payload.notification || {};
  self.registration.showNotification(title || "CivicConnect", {
    body: body || "",
    icon: "/icon-192.png",
    data: payload.data || {},
  });
});

self.addEventListener("notificationclick", (event) => {
  event.notification.close();
  const issueId = event.notification.data?.issue_id;
  const url = issueId ? `/issues/${issueId}` : "/";
  event.waitUntil(clients.openWindow(url));
});
