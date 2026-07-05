// Supabase Edge Function: classify_issue
//
// POST body:  { image_url: string, description?: string }
// Response:   { category_slug: string, confidence: number,
//               is_civic_issue: boolean, reason: string,
//               embedding: number[], duplicate_candidates: DuplicateCandidate[] }
//
// Orchestrates: Ollama (Gemma 3 4B) for classification + SigLIP sidecar for
// image embedding + PostGIS/pgvector query for nearby duplicates.

import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const OLLAMA_URL = Deno.env.get("OLLAMA_URL") ?? "http://ollama:11434";
const OLLAMA_MODEL = Deno.env.get("OLLAMA_MODEL") ?? "civic-gemma";
const SIGLIP_URL = Deno.env.get("SIGLIP_URL") ?? "http://siglip:8000";
const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_ROLE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

interface ClassifyRequest {
  image_url: string;
  description?: string;
  // Optional caller-provided GPS. If present, we run duplicate detection.
  latitude?: number;
  longitude?: number;
}

interface Classification {
  category_slug: string;
  confidence: number;
  is_civic_issue: boolean;
  reason: string;
}

interface DuplicateCandidate {
  id: string;
  title: string;
  distance_m: number;
  similarity: number;
  support_count: number;
}

async function classifyWithGemma(imageUrl: string): Promise<Classification> {
  const res = await fetch(`${OLLAMA_URL}/api/generate`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      model: OLLAMA_MODEL,
      prompt: "Classify this civic-issue photo. Respond with the JSON schema and nothing else.",
      images: [await fetchAsBase64(imageUrl)],
      stream: false,
      format: "json",
    }),
  });
  if (!res.ok) throw new Error(`ollama error ${res.status}: ${await res.text()}`);
  const body = await res.json();
  return JSON.parse(body.response) as Classification;
}

async function fetchAsBase64(url: string): Promise<string> {
  const r = await fetch(url);
  const buf = new Uint8Array(await r.arrayBuffer());
  let bin = "";
  for (const b of buf) bin += String.fromCharCode(b);
  return btoa(bin);
}

async function embedWithSigLIP(imageUrl: string): Promise<number[]> {
  const r = await fetch(`${SIGLIP_URL}/embed`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ image_url: imageUrl }),
  });
  if (!r.ok) throw new Error(`siglip error ${r.status}: ${await r.text()}`);
  const body = await r.json();
  return body.embedding;
}

async function findDuplicates(
  sb: ReturnType<typeof createClient>,
  embedding: number[],
  lat: number,
  lon: number,
  categorySlug: string,
): Promise<DuplicateCandidate[]> {
  const { data, error } = await sb.rpc("find_duplicate_candidates", {
    p_embedding: embedding,
    p_lat: lat,
    p_lon: lon,
    p_category_slug: categorySlug,
    p_radius_m: 200,
    p_similarity_threshold: 0.85,
  });
  if (error) throw error;
  return (data ?? []) as DuplicateCandidate[];
}

serve(async (req) => {
  if (req.method !== "POST") return new Response("method not allowed", { status: 405 });
  const body = (await req.json()) as ClassifyRequest;
  if (!body.image_url) return new Response("image_url required", { status: 400 });

  const sb = createClient(SUPABASE_URL, SERVICE_ROLE);

  const [classification, embedding] = await Promise.all([
    classifyWithGemma(body.image_url),
    embedWithSigLIP(body.image_url),
  ]);

  let duplicates: DuplicateCandidate[] = [];
  if (body.latitude !== undefined && body.longitude !== undefined) {
    duplicates = await findDuplicates(
      sb,
      embedding,
      body.latitude,
      body.longitude,
      classification.category_slug,
    );
  }

  return new Response(
    JSON.stringify({ ...classification, embedding, duplicate_candidates: duplicates }),
    { headers: { "Content-Type": "application/json" } },
  );
});
