import { useEffect, useState } from "react";
import { supabase } from "../lib/supabase";

interface UserRow {
  id: string;
  full_name: string | null;
  role: string;
  reputation_points: number;
  created_at: string;
}

const ROLES = ["citizen", "official", "moderator", "admin"] as const;
type Role = typeof ROLES[number];

export default function AdminDashboard() {
  const [users, setUsers] = useState<UserRow[]>([]);
  const [busy, setBusy] = useState<string | null>(null);
  const [search, setSearch] = useState("");

  function load() {
    supabase
      .from("profiles")
      .select("id,full_name,role,reputation_points,created_at")
      .order("created_at", { ascending: false })
      .limit(500)
      .then(({ data }) => setUsers((data ?? []) as UserRow[]));
  }

  useEffect(() => { load(); }, []);

  async function promote(userId: string, newRole: Role) {
    setBusy(userId);
    await supabase.rpc("promote_user", { target_uuid: userId, new_role: newRole });
    setBusy(null);
    load();
  }

  const visible = search.trim()
    ? users.filter((u) =>
        u.full_name?.toLowerCase().includes(search.toLowerCase()) ||
        u.id.includes(search)
      )
    : users;

  const stats = {
    total: users.length,
    citizens: users.filter((u) => u.role === "citizen").length,
    officials: users.filter((u) => u.role === "official").length,
    moderators: users.filter((u) => u.role === "moderator").length,
    admins: users.filter((u) => u.role === "admin").length,
  };

  return (
    <div style={{ padding: 24, height: "100%", overflowY: "auto" }}>
      <h1 style={{ marginBottom: 20 }}>Admin Dashboard</h1>

      {/* Stats */}
      <div style={{ display: "flex", gap: 12, marginBottom: 24, flexWrap: "wrap" }}>
        {[
          { label: "Total Users", val: stats.total },
          { label: "Citizens", val: stats.citizens },
          { label: "Officials", val: stats.officials },
          { label: "Moderators", val: stats.moderators },
          { label: "Admins", val: stats.admins },
        ].map(({ label, val }) => (
          <div
            key={label}
            style={{
              background: "#fff", border: "1px solid var(--border)", borderRadius: 8,
              padding: "12px 20px", minWidth: 120,
            }}
          >
            <div style={{ fontSize: 24, fontWeight: 700, color: "var(--text-h)" }}>{val}</div>
            <div style={{ fontSize: 12, color: "var(--text)", marginTop: 2 }}>{label}</div>
          </div>
        ))}
      </div>

      {/* Search */}
      <input
        placeholder="Search by name or user ID…"
        value={search}
        onChange={(e) => setSearch(e.target.value)}
        style={{ maxWidth: 360, marginBottom: 16 }}
      />

      {/* User table */}
      <div style={{ display: "flex", flexDirection: "column", gap: 8 }}>
        {visible.map((u) => (
          <div
            key={u.id}
            style={{
              background: "#fff", border: "1px solid var(--border)", borderRadius: 8,
              padding: "10px 16px", display: "flex", alignItems: "center", gap: 12,
            }}
          >
            <div style={{ flex: 1, minWidth: 0 }}>
              <div style={{ fontWeight: 600, fontSize: 14, color: "var(--text-h)" }}>
                {u.full_name ?? "—"}
              </div>
              <div style={{ fontSize: 11, color: "var(--text)", marginTop: 1 }}>
                {u.id} · {u.reputation_points} pts · joined {new Date(u.created_at).toLocaleDateString("en-IN")}
              </div>
            </div>
            <select
              value={u.role}
              disabled={busy === u.id}
              onChange={(e) => promote(u.id, e.target.value as Role)}
              style={{ width: "auto", padding: "4px 8px", fontSize: 13, borderRadius: 6 }}
            >
              {ROLES.map((r) => <option key={r} value={r}>{r}</option>)}
            </select>
            {busy === u.id && <span style={{ fontSize: 12, color: "var(--text)" }}>Saving…</span>}
          </div>
        ))}
      </div>
    </div>
  );
}
