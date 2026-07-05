import { useEffect } from "react";
import { BrowserRouter, Navigate, Route, Routes, Link, useLocation } from "react-router-dom";
import { useSession, useProfile } from "./lib/session";
import { registerWebPush, unregisterWebPush } from "./lib/fcm";
import PublicMap from "./pages/PublicMap";
import SignIn from "./pages/SignIn";
import OfficialDashboard from "./pages/OfficialDashboard";
import ModeratorDashboard from "./pages/ModeratorDashboard";
import AdminDashboard from "./pages/AdminDashboard";
import AnalyticsDashboard from "./pages/AnalyticsDashboard";

function NavBar() {
  const session = useSession();
  const profile = useProfile(session?.user ?? null);
  const loc = useLocation();

  async function signOut() {
    const { supabase } = await import("./lib/supabase");
    await supabase.auth.signOut();
  }

  const link = (to: string, label: string) => (
    <Link
      key={to}
      to={to}
      style={{
        color: loc.pathname === to ? "var(--accent)" : "var(--text-h)",
        textDecoration: "none",
        fontWeight: loc.pathname === to ? 600 : 400,
        fontSize: 14,
      }}
    >
      {label}
    </Link>
  );

  return (
    <nav style={{
      height: 52, minHeight: 52, display: "flex", alignItems: "center", gap: 20,
      padding: "0 16px", borderBottom: "1px solid var(--border)",
      background: "#fff", zIndex: 100,
    }}>
      <span style={{ fontWeight: 700, fontSize: 16, color: "var(--text-h)", letterSpacing: -0.3 }}>
        🏙️ CivicConnect
      </span>
      {link("/", "Map")}
      {profile?.role === "official" && link("/official", "Queue")}
      {profile?.role === "moderator" && link("/moderator", "Moderate")}
      {profile?.role === "admin" && link("/admin", "Admin")}
      {profile?.role === "admin" && link("/analytics", "Analytics")}

      <span style={{ marginLeft: "auto", display: "flex", alignItems: "center", gap: 12 }}>
        {session === undefined ? (
          <span style={{ fontSize: 13, color: "var(--text)" }}>Loading…</span>
        ) : session ? (
          <>
            <span style={{ fontSize: 13, color: "var(--text)" }}>
              {profile?.full_name ?? session.user.email}
              {profile?.role && profile.role !== "citizen" && (
                <span style={{
                  marginLeft: 6, fontSize: 11,
                  background: "var(--accent-bg)", color: "var(--accent)",
                  borderRadius: 4, padding: "2px 6px", fontWeight: 600,
                }}>
                  {profile.role}
                </span>
              )}
            </span>
            <button
              className="btn-ghost"
              style={{ padding: "4px 10px", fontSize: 13 }}
              onClick={signOut}
            >
              Sign out
            </button>
          </>
        ) : (
          <Link to="/sign-in">
            <button className="btn-primary" style={{ padding: "6px 14px", fontSize: 13 }}>
              Sign in
            </button>
          </Link>
        )}
      </span>
    </nav>
  );
}

// Guard: waits for session to resolve before redirecting
function AuthGuard({ role, element }: { role: string; element: React.ReactElement }) {
  const session = useSession();
  const profile = useProfile(session?.user ?? null);

  if (session === undefined || (session && !profile)) {
    return <div style={{ padding: 40, textAlign: "center", color: "var(--text)" }}>Loading…</div>;
  }
  if (!session || profile?.role !== role) return <Navigate to="/" />;
  return element;
}

export default function App() {
  const session = useSession();

  useEffect(() => {
    if (session?.user) {
      registerWebPush(session.user.id);
    } else if (session === null) {
      const prev = sessionStorage.getItem("cc_last_uid");
      if (prev) { unregisterWebPush(prev); sessionStorage.removeItem("cc_last_uid"); }
    }
    if (session?.user) sessionStorage.setItem("cc_last_uid", session.user.id);
  }, [session?.user?.id]);

  return (
    <BrowserRouter>
      <NavBar />
      <div style={{ flex: 1, position: "relative", overflow: "hidden" }}>
        <Routes>
          <Route path="/" element={<PublicMap session={session} />} />
          <Route path="/sign-in" element={
            session === undefined ? <div style={{ padding: 40, textAlign: "center" }}>Loading…</div> :
            session ? <Navigate to="/" /> : <SignIn />
          } />
          <Route path="/official" element={<AuthGuard role="official" element={<OfficialDashboard />} />} />
          <Route path="/moderator" element={<AuthGuard role="moderator" element={<ModeratorDashboard />} />} />
          <Route path="/admin" element={<AuthGuard role="admin" element={<AdminDashboard />} />} />
          <Route path="/analytics" element={<AuthGuard role="admin" element={<AnalyticsDashboard />} />} />
        </Routes>
      </div>
    </BrowserRouter>
  );
}
