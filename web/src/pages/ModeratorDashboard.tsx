import { useEffect, useState } from "react";
import { supabase } from "../lib/supabase";

interface Issue {
  id: string;
  title: string;
  status: string;
  severity: number;
  support_count: number;
  created_at: string;
  locality: string | null;
}

export default function ModeratorDashboard() {
  const [issues, setIssues] = useState<Issue[]>([]);
  const [busy, setBusy] = useState<string | null>(null);

  function load() {
    supabase
      .from("issues")
      .select("id,title,status,severity,support_count,created_at,locality")
      .neq("status", "closed_hidden")
      .order("created_at", { ascending: false })
      .limit(200)
      .then(({ data }) => setIssues((data ?? []) as Issue[]));
  }

  useEffect(() => { load(); }, []);

  async function hide(id: string) {
    setBusy(id);
    await supabase.from("issues").update({ status: "closed_hidden" }).eq("id", id);
    setBusy(null);
    load();
  }

  async function unhide(id: string) {
    setBusy(id + "u");
    await supabase.from("issues").update({ status: "closed" }).eq("id", id);
    setBusy(null);
    load();
  }

  return (
    <div style={{ padding: 24, height: "100%", overflowY: "auto" }}>
      <h1 style={{ marginBottom: 16 }}>Moderation Queue</h1>
      <p style={{ color: "var(--text)", marginBottom: 20, fontSize: 14 }}>
        Review reported issues. Hide inappropriate or duplicate reports.
      </p>
      {issues.length === 0 ? (
        <p style={{ color: "var(--text)" }}>No issues to moderate.</p>
      ) : (
        <div style={{ display: "flex", flexDirection: "column", gap: 8 }}>
          {issues.map((issue) => (
            <div
              key={issue.id}
              style={{
                background: "#fff", border: "1px solid var(--border)", borderRadius: 8,
                padding: "12px 16px", display: "flex", alignItems: "center", gap: 12,
              }}
            >
              <div style={{ flex: 1, minWidth: 0 }}>
                <div style={{ fontWeight: 600, fontSize: 14, color: "var(--text-h)" }}>{issue.title}</div>
                <div style={{ fontSize: 12, color: "var(--text)", marginTop: 2 }}>
                  {issue.locality ?? "—"} · {new Date(issue.created_at).toLocaleDateString("en-IN")} · sev {issue.severity} · {issue.support_count} supports
                </div>
              </div>
              <span style={{ fontSize: 12, color: "var(--text)", flexShrink: 0 }}>
                {issue.status.replace(/_/g, " ")}
              </span>
              <div style={{ display: "flex", gap: 6 }}>
                {issue.status !== "closed_hidden" ? (
                  <button
                    style={{ fontSize: 12, padding: "4px 10px", background: "#fef2f2", color: "#ef4444", border: "1px solid #fca5a5", borderRadius: 6, cursor: "pointer" }}
                    disabled={busy === issue.id}
                    onClick={() => hide(issue.id)}
                  >
                    {busy === issue.id ? "…" : "Hide"}
                  </button>
                ) : (
                  <button
                    className="btn-ghost"
                    style={{ fontSize: 12, padding: "4px 10px" }}
                    disabled={busy === issue.id + "u"}
                    onClick={() => unhide(issue.id)}
                  >
                    {busy === issue.id + "u" ? "…" : "Unhide"}
                  </button>
                )}
              </div>
            </div>
          ))}
        </div>
      )}
    </div>
  );
}
