import { useEffect } from "react";
import { BrowserRouter, Navigate, Route, Routes, Link } from "react-router-dom";
import { useSession, useProfile } from "./lib/session";
import { registerWebPush, unregisterWebPush } from "./lib/fcm";
import PublicMap from "./pages/PublicMap";
import SignIn from "./pages/SignIn";
import OfficialDashboard from "./pages/OfficialDashboard";
import ModeratorDashboard from "./pages/ModeratorDashboard";
import AdminDashboard from "./pages/AdminDashboard";
import AnalyticsDashboard from "./pages/AnalyticsDashboard";

export default function App() {
  const session = useSession();
  const profile = useProfile(session?.user ?? null);

  useEffect(() => {
    if (session?.user) {
      registerWebPush(session.user.id);
    } else if (session === null) {
      // session resolved to null (signed out), clean up
      const prev = sessionStorage.getItem("cc_last_uid");
      if (prev) { unregisterWebPush(prev); sessionStorage.removeItem("cc_last_uid"); }
    }
    if (session?.user) sessionStorage.setItem("cc_last_uid", session.user.id);
  }, [session?.user?.id]);

  return (
    <BrowserRouter>
      <nav style={{ padding: 12, borderBottom: "1px solid #eee", display: "flex", gap: 16 }}>
        <Link to="/">Map</Link>
        {profile?.role === "official" && <Link to="/official">Queue</Link>}
        {profile?.role === "moderator" && <Link to="/moderator">Moderate</Link>}
        {profile?.role === "admin" && (
          <>
            <Link to="/admin">Admin</Link>
            <Link to="/analytics">Analytics</Link>
          </>
        )}
        <span style={{ marginLeft: "auto" }}>
          {session ? profile?.full_name ?? session.user.email : <Link to="/sign-in">Sign in</Link>}
        </span>
      </nav>
      <Routes>
        <Route path="/" element={<PublicMap />} />
        <Route path="/sign-in" element={session ? <Navigate to="/" /> : <SignIn />} />
        <Route path="/official" element={
          profile?.role === "official" ? <OfficialDashboard /> : <Navigate to="/" />
        } />
        <Route path="/moderator" element={
          profile?.role === "moderator" ? <ModeratorDashboard /> : <Navigate to="/" />
        } />
        <Route path="/admin" element={
          profile?.role === "admin" ? <AdminDashboard /> : <Navigate to="/" />
        } />
        <Route path="/analytics" element={
          profile?.role === "admin" ? <AnalyticsDashboard /> : <Navigate to="/" />
        } />
      </Routes>
    </BrowserRouter>
  );
}
