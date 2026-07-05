import { useEffect, useState } from "react";
import { supabase } from "../lib/supabase";

type Status = "reported" | "under_review" | "assigned" | "in_progress" | "resolved" | "closed";

interface QueueRow {
  id: string;
  title: string;
  severity: number;
  status: Status;
  support_count: number;
  locality: string | null;
  created_at: string;
}

const STATUS_NEXT: Record<Status, Status[]> = {
  reported: ["under_review", "assigned"],
  under_review: ["assigned", "in_progress"],
  assigned: ["in_progress"],
  in_progress: ["resolved"],
  resolved: ["closed"],
  closed: [],
};

const STATUS_COLOR: Record<Status, string> = {
  reported: "#64748b", under_review: "#8b5cf6", assigned: "#3b82f6",
  in_progress: "#f59e0b", resolved: "#22c55e", closed: "#94a3b8",
};

const SEV_COLOR: Record<number, string> = {
  1: "#22c55e", 2: "#84cc16", 3: "#f59e0b", 4: "#f97316", 5: "#ef4444",
};

export default function OfficialDashboard() {
  const [rows, setRows] = useState<QueueRow[]>([]);
  const [busy, setBusy] = useState<string | null>(null);
  const [filter, setFilter] = useState<Status | "all">("all");

  function load() {
    let q = supabase
      .from("issues")
      .select("id,title,severity,status,support_count,locality,created_at")
      .not("status", "in", '("resolved","closed")')
      .order("severity", { ascending: false })
      .order("created_at", { ascending: true })
      .limit(200);
    supabase
      .from("issues")
      .select("id,title,severity,status,support_count,locality,created_at")
      .order("severity", { ascending: false })
      .order("created_at", { ascending: true })
      .limit(200)
      .then(({ data }) => setRows((data ?? []) as QueueRow[]));
    void q;
  }

  useEffect(() => { load(); }, []);

  async function advance(id: string, toStatus: Status) {
    setBusy(id + toStatus);
    await supabase.from("issues").update({ status: toStatus }).eq("id", id);
    setBusy(null);
    load();
  }

  const visible = filter === "all" ? rows : rows.filter((r) => r.status === filter);

  return (
    <div style={{ padding: 24, height: "100%", overflowY: "auto" }}>
      <div style={{ display: "flex", alignItems: "center", gap: 12, marginBottom: 20 }}>
        <h1 style={{ margin: 0 }}>Department Queue</h1>
        <span style={{ marginLeft: "auto", fontSize: 13, color: "var(--text)" }}>{visible.length} issues</span>
        <select
          value={filter}
          onChange={(e) => setFilter(e.target.value as Status | "all")}
          style={{ width: "auto", padding: "6px 10px", fontSize: 13 }}
        >
          <option value="all">All statuses</option>
          {(Object.keys(STATUS_NEXT) as Status[]).map((s) => (
            <option key={s} value={s}>{s.replace(/_/g, " ")}</option>
          ))}
        </select>
      </div>

      {visible.length === 0 ? (
        <p style={{ color: "var(--text)" }}>No issues in queue.</p>
      ) : (
        <div style={{ display: "flex", flexDirection: "column", gap: 10 }}>
          {visible.map((r) => (
            <div
              key={r.id}
              style={{
                background: "#fff", border: "1px solid var(--border)", borderRadius: 8,
                padding: "12px 16px", display: "flex", alignItems: "center", gap: 12,
              }}
            >
              <span style={{
                width: 28, height: 28, borderRadius: "50%", background: SEV_COLOR[r.severity],
                display: "flex", alignItems: "center", justifyContent: "center",
                color: "#fff", fontWeight: 700, fontSize: 13, flexShrink: 0,
              }}>{r.severity}</span>
              <div style={{ flex: 1, minWidth: 0 }}>
                <div style={{ fontWeight: 600, fontSize: 14, color: "var(--text-h)", whiteSpace: "nowrap", overflow: "hidden", textOverflow: "ellipsis" }}>
                  {r.title}
                </div>
                <div style={{ fontSize: 12, color: "var(--text)", marginTop: 2 }}>
                  {r.locality ?? "—"} · {new Date(r.created_at).toLocaleDateString("en-IN")} · {r.support_count} supports
                </div>
              </div>
              <span style={{
                background: STATUS_COLOR[r.status] + "22", color: STATUS_COLOR[r.status],
                padding: "3px 8px", borderRadius: 4, fontSize: 12, fontWeight: 600, flexShrink: 0,
              }}>
                {r.status.replace(/_/g, " ")}
              </span>
              <div style={{ display: "flex", gap: 6, flexShrink: 0 }}>
                {STATUS_NEXT[r.status].map((next) => (
                  <button
                    key={next}
                    className="btn-primary"
                    style={{ fontSize: 12, padding: "4px 10px" }}
                    disabled={busy === r.id + next}
                    onClick={() => advance(r.id, next)}
                  >
                    {busy === r.id + next ? "…" : `→ ${next.replace(/_/g, " ")}`}
                  </button>
                ))}
              </div>
            </div>
          ))}
        </div>
      )}
    </div>
  );
}
