// Supabase Edge Function: send_fcm
//
// Invoked by pg_net.http_post inside notification triggers, or callable from
// server-side code. Fans out a notification to every registered FCM token
// for the target user.
//
// POST body: { user_id: string, title: string, body: string, data?: object }

import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_ROLE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const FCM_SERVER_KEY = Deno.env.get("FCM_SERVER_KEY")!;

serve(async (req) => {
  if (req.method !== "POST") return new Response("method not allowed", { status: 405 });
  const { user_id, title, body, data } = await req.json();

  const sb = createClient(SUPABASE_URL, SERVICE_ROLE);
  const { data: tokens, error } = await sb
    .from("fcm_tokens")
    .select("token, platform")
    .eq("user_id", user_id);
  if (error) return new Response(JSON.stringify({ error: error.message }), { status: 500 });

  const results = await Promise.all(
    (tokens ?? []).map((t) =>
      fetch("https://fcm.googleapis.com/fcm/send", {
        method: "POST",
        headers: {
          Authorization: `key=${FCM_SERVER_KEY}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          to: t.token,
          notification: { title, body },
          data: data ?? {},
        }),
      }).then((r) => ({ token: t.token, status: r.status })),
    ),
  );

  return new Response(JSON.stringify({ sent: results.length, results }), {
    headers: { "Content-Type": "application/json" },
  });
});
