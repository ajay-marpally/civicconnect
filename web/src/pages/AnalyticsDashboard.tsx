import { useEffect, useState } from "react";
import { supabase } from "../lib/supabase";

interface Stats {
  total: number;
  by_status: Record<string, number>;
  by_category: Record<string, number>;
  avg_severity: number;
  resolved_rate: number;
}

const STATUS_COLOR: Record<string, string> = {
  reported: "#64748b", under_review: "#8b5cf6", assigned: "#3b82f6",
  in_progress: "#f59e0b", resolved: "#22c55e", closed: "#94a3b8", closed_hidden: "#e11d48",
};

export default function AnalyticsDashboard() {
  const [stats, setStats] = useState<Stats | null>(null);

  useEffect(() => {
    supabase
      .from("issues")
      .select("status,severity,category_id,issue_categories(name)")
      .limit(5000)
      .then(({ data }) => {
        if (!data) return;
        const by_status: Record<string, number> = {};
        const by_category: Record<string, number> = {};
        let sevSum = 0;
        for (const row of data as unknown as Array<{ status: string; severity: number; issue_categories?: { name: string } | { name: string }[] | null }>) {
          by_status[row.status] = (by_status[row.status] ?? 0) + 1;
          const ic = row.issue_categories;
          const cat = (Array.isArray(ic) ? ic[0]?.name : ic?.name) ?? "Uncategorised";
          by_category[cat] = (by_category[cat] ?? 0) + 1;
          sevSum += row.severity;
        }
        const total = data.length;
        const resolved = (by_status["resolved"] ?? 0) + (by_status["closed"] ?? 0);
        setStats({
          total,
          by_status,
          by_category,
          avg_severity: total ? +(sevSum / total).toFixed(2) : 0,
          resolved_rate: total ? +((resolved / total) * 100).toFixed(1) : 0,
        });
      });
  }, []);

  if (!stats) return <div style={{ padding: 40, textAlign: "center", color: "var(--text)" }}>Loading analytics…</div>;

  const maxStatus = Math.max(...Object.values(stats.by_status), 1);
  const maxCat = Math.max(...Object.values(stats.by_category), 1);

  return (
    <div style={{ padding: 24, height: "100%", overflowY: "auto" }}>
      <h1 style={{ marginBottom: 20 }}>City Analytics</h1>

      {/* KPIs */}
      <div style={{ display: "flex", gap: 12, marginBottom: 28, flexWrap: "wrap" }}>
        {[
          { label: "Total Issues", val: stats.total },
          { label: "Avg Severity", val: stats.avg_severity },
          { label: "Resolution Rate", val: stats.resolved_rate + "%" },
        ].map(({ label, val }) => (
          <div
            key={label}
            style={{
              background: "#fff", border: "1px solid var(--border)", borderRadius: 8,
              padding: "14px 24px", minWidth: 140,
            }}
          >
            <div style={{ fontSize: 28, fontWeight: 700, color: "var(--accent)" }}>{val}</div>
            <div style={{ fontSize: 13, color: "var(--text)", marginTop: 2 }}>{label}</div>
          </div>
        ))}
      </div>

      <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 20, maxWidth: 900 }}>
        {/* By Status */}
        <div style={{ background: "#fff", border: "1px solid var(--border)", borderRadius: 8, padding: 16 }}>
          <h2 style={{ fontSize: 15, marginBottom: 14 }}>Issues by Status</h2>
          {Object.entries(stats.by_status)
            .sort((a, b) => b[1] - a[1])
            .map(([status, count]) => (
              <div key={status} style={{ marginBottom: 10 }}>
                <div style={{ display: "flex", justifyContent: "space-between", fontSize: 13, marginBottom: 3 }}>
                  <span style={{ color: STATUS_COLOR[status] ?? "var(--text)", fontWeight: 500 }}>
                    {status.replace(/_/g, " ")}
                  </span>
                  <span style={{ fontWeight: 600, color: "var(--text-h)" }}>{count}</span>
                </div>
                <div style={{ background: "var(--surface)", borderRadius: 4, height: 6 }}>
                  <div style={{
                    width: `${(count / maxStatus) * 100}%`,
                    height: "100%", borderRadius: 4,
                    background: STATUS_COLOR[status] ?? "var(--accent)",
                  }} />
                </div>
              </div>
            ))}
        </div>

        {/* By Category */}
        <div style={{ background: "#fff", border: "1px solid var(--border)", borderRadius: 8, padding: 16 }}>
          <h2 style={{ fontSize: 15, marginBottom: 14 }}>Issues by Category</h2>
          {Object.entries(stats.by_category)
            .sort((a, b) => b[1] - a[1])
            .slice(0, 10)
            .map(([cat, count]) => (
              <div key={cat} style={{ marginBottom: 10 }}>
                <div style={{ display: "flex", justifyContent: "space-between", fontSize: 13, marginBottom: 3 }}>
                  <span style={{ color: "var(--text)" }}>{cat}</span>
                  <span style={{ fontWeight: 600, color: "var(--text-h)" }}>{count}</span>
                </div>
                <div style={{ background: "var(--surface)", borderRadius: 4, height: 6 }}>
                  <div style={{
                    width: `${(count / maxCat) * 100}%`,
                    height: "100%", borderRadius: 4, background: "var(--accent)",
                  }} />
                </div>
              </div>
            ))}
        </div>
      </div>
    </div>
  );
}
