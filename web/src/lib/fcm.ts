import { initializeApp } from "firebase/app";
import { getMessaging, getToken, onMessage, type Messaging } from "firebase/messaging";
import { supabase } from "./supabase";

// Web push registration for CivicConnect.
// Requires a Firebase web app + VAPID key + the service worker at
// /firebase-messaging-sw.js. All values come from Vite env vars.

const config = {
  apiKey: import.meta.env.VITE_FCM_API_KEY,
  authDomain: import.meta.env.VITE_FCM_AUTH_DOMAIN,
  projectId: import.meta.env.VITE_FCM_PROJECT_ID,
  messagingSenderId: import.meta.env.VITE_FCM_SENDER_ID,
  appId: import.meta.env.VITE_FCM_APP_ID,
};

let messaging: Messaging | null = null;

function isConfigured(): boolean {
  return Boolean(config.apiKey && config.projectId && config.appId);
}

function ensureMessaging(): Messaging {
  if (!messaging) {
    const app = initializeApp(config);
    messaging = getMessaging(app);
  }
  return messaging;
}

export async function registerWebPush(userId: string): Promise<void> {
  if (!isConfigured() || typeof Notification === "undefined") return;
  if (!("serviceWorker" in navigator)) return;

  const permission = await Notification.requestPermission();
  if (permission !== "granted") return;

  const registration = await navigator.serviceWorker.register(
    "/firebase-messaging-sw.js",
  );

  const token = await getToken(ensureMessaging(), {
    vapidKey: import.meta.env.VITE_FCM_VAPID_KEY,
    serviceWorkerRegistration: registration,
  });

  if (!token) return;
  await supabase.from("fcm_tokens").upsert({
    user_id: userId,
    token,
    platform: "web",
    updated_at: new Date().toISOString(),
  });

  onMessage(ensureMessaging(), (payload) => {
    console.log("Foreground message", payload);
  });
}

export async function unregisterWebPush(userId: string): Promise<void> {
  if (!isConfigured() || typeof Notification === "undefined") return;
  const registrations = await navigator.serviceWorker.getRegistrations();
  for (const r of registrations) await r.unregister();
  await supabase.from("fcm_tokens").delete().eq("user_id", userId).eq("platform", "web");
}
