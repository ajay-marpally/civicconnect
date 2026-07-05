# 🏙️ CivicConnect

**Civic issue reporting & community engagement platform** — built for hackathon demo.

Citizens report problems (potholes, water leaks, streetlights, garbage, drainage) with photos and pinned GPS locations. Municipal officials work them through a defined lifecycle. The community supports (upvotes) issues to surface what matters most, and admins get city-wide analytics.

---

## 🚀 Live Demo — Quick Start for Judges

Open the deployed app (or run locally, see below) and sign in with any demo account:

| Role | Email | Password |
|---|---|---|
| 👑 Admin | `admin.civicconnect2026@gmail.com` | `CivicDemo@2026` |
| 🏛️ Official (PWD Roads) | `official.civicconnect2026@gmail.com` | `CivicDemo@2026` |
| 🛡️ Moderator | `moderator.civicconnect2026@gmail.com` | `CivicDemo@2026` |
| 👤 Citizen | `citizen.civicconnect2026@gmail.com` | `CivicDemo@2026` |

The map comes pre-seeded with **12 realistic issues across Hyderabad** (potholes, floods, power cuts…) in varied lifecycle states.

### 3-Minute Demo Script

1. **Public map (no login)** — open `/`. Colored dots = issues by severity (green→red). Clusters expand on click. Click a dot for details.
2. **Citizen flow** — sign in as *Citizen* → **+ Report Issue** → click anywhere on the map → type a title → hit **✨ Auto-fill with AI** (Gemini picks category & severity) → attach photos → Submit. New pin appears instantly. Open any issue → **▲ Support** to upvote.
3. **Official flow** — sign in as *Official* → **Queue** tab. Issues sorted by severity. One-click advance: `reported → under review → assigned → in progress → resolved`.
4. **Moderator flow** — sign in as *Moderator* → **Moderate** tab. Hide/unhide inappropriate reports.
5. **Admin flow** — sign in as *Admin* → **Admin** tab (user stats, role management via dropdown) and **Analytics** tab (KPIs, status & category breakdowns).

---

## 🧱 Stack

| Layer | Choice |
|---|---|
| Web | Vite + React 19 + TypeScript |
| Maps | MapLibre GL + OpenStreetMap tiles |
| Backend | Supabase (Postgres 16 + PostGIS + pgvector + Auth + Storage + Realtime + Edge Functions) |
| Mobile | Flutter (Riverpod, GoRouter, `maplibre_gl`) — in `mobile/` |
| AI triage | Gemini 2.5 Flash — auto-suggests category & severity in the report form |
| AI classification | Gemma via Ollama (self-hosted) — in `ai/` |
| AI embeddings | SigLIP vision encoder (duplicate detection) |
| Push | FCM (optional, off by default) |

## 🏗️ Architecture Highlights

- **PostGIS geography** columns + GiST index for spatial queries; `issues_map` view returns plain lon/lat so the client drops rows straight into GeoJSON.
- **Row-Level Security everywhere** — citizens can only edit their own unassigned reports; officials only their department's issues; role elevation only via `promote_user()` RPC (admin-gated in SQL).
- **Anonymous reporting** — `issues_view` masks reporter identity at the database layer, not in client code.
- **Support counts** maintained by trigger; `toggle_issue_support()` RPC is idempotent.
- **Full status audit trail** — every status change auto-logged to `issue_status_events` by trigger with the acting user.
- **Photo evidence** — images stored in Supabase Storage (`issues` bucket), RLS lets only the reporter or assigned official attach.
- **pgvector (768-dim)** image embeddings + IVFFlat index ready for AI duplicate detection (`edge_functions/detect_duplicates`).

## 📁 Repo Layout

```
web/              React web app (the demo)
mobile/           Flutter app
supabase/         Migrations (11) + seed + config
edge_functions/   classify_issue, detect_duplicates, send_fcm
ai/               Ollama classifier + SigLIP sidecar
```

## 💻 Local Development

```bash
cd web
cp .env.example .env   # Supabase keys pre-filled; add VITE_GEMINI_API_KEY for AI auto-fill
npm install
npm run dev            # → http://localhost:5173
```

Full local stack (optional):

```bash
cp .env.example .env
supabase start     # local Postgres + Auth + Storage
docker compose up --build
```

## 🗄️ Database

11 migrations in `supabase/migrations/`, in order: identity/RBAC → issues lifecycle → community → events/notifications → reputation/badges → duplicate detection → storage buckets → map view/RPCs → demo accounts → reference data → demo issues.

Apply to a linked project:

```bash
supabase db push --linked
```

All seeds are idempotent — safe to re-run.

## 🌐 Deploy (Vercel)

```bash
cd web
npx vercel --prod
```

Set these Environment Variables in the Vercel project (copy from `web/.env`):

| Variable | Value |
|---|---|
| `VITE_SUPABASE_URL` | `https://acmnaxzffqlmaafaylak.supabase.co` |
| `VITE_SUPABASE_ANON_KEY` | *(anon key from `web/.env`)* |
| `VITE_GEMINI_API_KEY` | *(optional — AI features)* |

`web/vercel.json` already handles SPA rewrites. After deploy, add the Vercel URL to **Supabase Dashboard → Auth → URL Configuration → Redirect URLs** so OAuth/magic links work.

## 🔮 Roadmap

- AI category suggestion on photo upload (Gemma classifier wired via edge function)
- Duplicate detection via SigLIP embeddings (schema + index already in place)
- Community discussions, events & volunteering (tables migrated, UI pending)
- Reputation points & badges (Civic Watchdog, Local Hero…)
- Flutter mobile app parity
