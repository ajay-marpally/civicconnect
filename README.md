# CivicConnect

Civic issue reporting & community engagement platform.

Citizens report problems (potholes, water leaks, streetlights, garbage, drainage) with photos + GPS. Municipal officials work them through a defined lifecycle. Community discussions, upvoting, events, and volunteering close the feedback loop.

## Stack

| Layer | Choice |
|---|---|
| Mobile | Flutter (Riverpod, GoRouter, `maplibre_gl`) |
| Web | Vite + React + TypeScript |
| Backend | Supabase (Postgres 16 + PostGIS + pgvector + Auth + Storage + Realtime + Edge Functions) |
| Maps | MapLibre GL + OpenStreetMap |
| AI classification | Gemma 3 4B via Ollama (self-hosted) |
| AI embeddings | SigLIP (Google open-source vision encoder) |
| Push notifications | FCM |

## Roles

- **Citizen** — report, discuss, support, register for events
- **Municipal Official** — manage complaints for their department
- **Community Moderator** — moderate discussions, verify reports
- **Administrator** — users, roles, categories, departments, analytics

## Local development

```bash
cp .env.example .env  # fill Supabase keys, FCM server key
docker compose up --build
# separate terminals:
cd mobile && flutter run
cd web && npm run dev
```

See [`.claude/plans/civicconnect-civic-issue-reporting-parallel-wreath.md`](../../.claude/plans/civicconnect-civic-issue-reporting-parallel-wreath.md) for the full plan.
