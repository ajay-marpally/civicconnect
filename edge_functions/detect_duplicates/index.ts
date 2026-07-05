// Supabase Edge Function: detect_duplicates
//
// Wraps the find_duplicate_candidates SQL function so clients can query
// "any similar reports near here?" without going through classify_issue.
//
// POST body: { embedding: number[], latitude: number, longitude: number,
//              category_slug?: string, radius_m?: number, similarity?: number }

import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_ROLE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

serve(async (req) => {
  if (req.method !== "POST") return new Response("method not allowed", { status: 405 });
  const b = await req.json();
  const sb = createClient(SUPABASE_URL, SERVICE_ROLE);

  const { data, error } = await sb.rpc("find_duplicate_candidates", {
    p_embedding: b.embedding,
    p_lat: b.latitude,
    p_lon: b.longitude,
    p_category_slug: b.category_slug ?? null,
    p_radius_m: b.radius_m ?? 200,
    p_similarity_threshold: b.similarity ?? 0.85,
  });

  if (error) return new Response(JSON.stringify({ error: error.message }), { status: 500 });
  return new Response(JSON.stringify({ candidates: data ?? [] }), {
    headers: { "Content-Type": "application/json" },
  });
});
