import { useEffect, useState } from "react";
import { supabase } from "../lib/supabase";

interface QueueRow {
  id: string;
  title: string;
  severity: number;
  status: string;
  support_count: number;
  created_at: string;
}

export default function OfficialDashboard() {
  const [rows, setRows] = useState<QueueRow[]>([]);
  useEffect(() => {
    supabase.from("issues")
      .select("id,title,severity,status,support_count,created_at")
      .not("status", "in", '("resolved","closed","closed_hidden")')
      .order("severity", { ascending: false })
      .order("created_at", { ascending: true })
      .limit(100)
      .then(({ data }) => setRows((data ?? []) as QueueRow[]));
  }, []);

  return (
    <div style={{ padding: 24 }}>
      <h1>Department queue</h1>
      <table style={{ width: "100%", borderCollapse: "collapse" }}>
        <thead>
          <tr>
            <th align="left">Title</th>
            <th>Severity</th>
            <th>Status</th>
            <th>Supports</th>
            <th>Filed</th>
          </tr>
        </thead>
        <tbody>
          {rows.map((r) => (
            <tr key={r.id}>
              <td>{r.title}</td>
              <td align="center">{r.severity}</td>
              <td align="center">{r.status}</td>
              <td align="center">{r.support_count}</td>
              <td>{new Date(r.created_at).toLocaleString()}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}
