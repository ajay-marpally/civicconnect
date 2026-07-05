import { type FormEvent, useState } from "react";
import { supabase } from "../lib/supabase";

type Tab = "password" | "magic";

export default function SignIn() {
  const [tab, setTab] = useState<Tab>("password");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [info, setInfo] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  async function signInPassword(e: FormEvent) {
    e.preventDefault();
    setBusy(true); setError(null); setInfo(null);
    const { error } = await supabase.auth.signInWithPassword({ email, password });
    setBusy(false);
    if (error) setError(error.message);
    // on success the session listener redirects automatically
  }

  async function signUpPassword(e: FormEvent) {
    e.preventDefault();
    setBusy(true); setError(null); setInfo(null);
    const { error } = await supabase.auth.signUp({ email, password });
    setBusy(false);
    if (error) setError(error.message);
    else setInfo("Check your email for a confirmation link, then sign in.");
  }

  async function sendMagicLink(e: FormEvent) {
    e.preventDefault();
    setBusy(true); setError(null); setInfo(null);
    const { error } = await supabase.auth.signInWithOtp({
      email,
      options: { emailRedirectTo: window.location.origin },
    });
    setBusy(false);
    if (error) setError(error.message);
    else setInfo("Magic link sent! Check your inbox and click the link to sign in.");
  }

  async function signInGoogle() {
    setBusy(true); setError(null); setInfo(null);
    const { error } = await supabase.auth.signInWithOAuth({
      provider: "google",
      options: { redirectTo: window.location.origin },
    });
    if (error) { setError(error.message); setBusy(false); }
  }

  const tabStyle = (t: Tab) => ({
    flex: 1, padding: "8px 0", fontSize: 14, fontWeight: tab === t ? 600 : 400,
    background: tab === t ? "var(--accent)" : "var(--surface)",
    color: tab === t ? "#fff" : "var(--text)",
    border: "1px solid var(--border)",
    borderRadius: t === "password" ? "6px 0 0 6px" : "0 6px 6px 0",
    cursor: "pointer",
  } as React.CSSProperties);

  return (
    <div style={{
      display: "flex", alignItems: "center", justifyContent: "center",
      height: "100%", padding: 24, background: "var(--surface)",
    }}>
      <div style={{
        width: "100%", maxWidth: 400, background: "#fff", borderRadius: 12,
        boxShadow: "0 4px 24px rgba(0,0,0,0.10)", padding: 32,
      }}>
        <h1 style={{ fontSize: 22, margin: "0 0 4px" }}>🏙️ CivicConnect</h1>
        <p style={{ color: "var(--text)", marginBottom: 24, fontSize: 14 }}>
          Report and track civic issues in your city.
        </p>

        {/* Google */}
        <button
          onClick={signInGoogle}
          disabled={busy}
          style={{
            width: "100%", padding: 12, background: "#fff", border: "1px solid var(--border)",
            borderRadius: 8, fontSize: 15, fontWeight: 500, display: "flex", alignItems: "center",
            justifyContent: "center", gap: 10, marginBottom: 20, cursor: "pointer",
          }}
        >
          <svg width="18" height="18" viewBox="0 0 48 48">
            <path fill="#EA4335" d="M24 9.5c3.1 0 5.8 1.1 8 2.9l6-6C34.2 3.2 29.4 1 24 1 14.8 1 7 6.7 3.7 14.6l7 5.4C12.5 13.6 17.8 9.5 24 9.5z"/>
            <path fill="#4285F4" d="M46.5 24.5c0-1.6-.1-3.1-.4-4.5H24v8.5h12.7c-.6 3-2.3 5.6-4.8 7.3l7.4 5.7c4.3-4 6.2-9.8 7.2-17z"/>
            <path fill="#FBBC05" d="M10.7 28.5A14.5 14.5 0 0 1 9.5 24c0-1.6.3-3.1.7-4.5L3.3 14.1A23.8 23.8 0 0 0 .5 24c0 3.8.9 7.4 2.5 10.6l7.7-6.1z"/>
            <path fill="#34A853" d="M24 47c5.4 0 10-1.8 13.3-4.8l-7.4-5.7c-1.9 1.3-4.3 2-5.9 2-6.2 0-11.5-4.1-13.3-9.8L3 34.2C6.4 41.5 14.5 47 24 47z"/>
          </svg>
          Continue with Google
        </button>

        <div style={{ display: "flex", alignItems: "center", gap: 8, marginBottom: 20 }}>
          <div style={{ flex: 1, height: 1, background: "var(--border)" }} />
          <span style={{ fontSize: 12, color: "var(--text)" }}>or</span>
          <div style={{ flex: 1, height: 1, background: "var(--border)" }} />
        </div>

        {/* Tab switch */}
        <div style={{ display: "flex", marginBottom: 16 }}>
          <button style={tabStyle("password")} onClick={() => { setTab("password"); setError(null); setInfo(null); }}>
            Password
          </button>
          <button style={tabStyle("magic")} onClick={() => { setTab("magic"); setError(null); setInfo(null); }}>
            Magic Link
          </button>
        </div>

        {tab === "password" ? (
          <form onSubmit={signInPassword} style={{ display: "flex", flexDirection: "column", gap: 10 }}>
            <input type="email" placeholder="Email" value={email} onChange={(e) => setEmail(e.target.value)} required />
            <input type="password" placeholder="Password" value={password} onChange={(e) => setPassword(e.target.value)} required />
            <button type="submit" className="btn-primary" disabled={busy} style={{ padding: 11, fontWeight: 600 }}>
              {busy ? "Signing in…" : "Sign in"}
            </button>
            <button
              type="button"
              className="btn-ghost"
              disabled={busy}
              style={{ padding: 10 }}
              onClick={signUpPassword}
            >
              Create account
            </button>
          </form>
        ) : (
          <form onSubmit={sendMagicLink} style={{ display: "flex", flexDirection: "column", gap: 10 }}>
            <input type="email" placeholder="Email" value={email} onChange={(e) => setEmail(e.target.value)} required />
            <button type="submit" className="btn-primary" disabled={busy} style={{ padding: 11, fontWeight: 600 }}>
              {busy ? "Sending…" : "Send magic link"}
            </button>
          </form>
        )}

        {error && (
          <div style={{ marginTop: 12, background: "#fef2f2", color: "var(--danger)", padding: "10px 12px", borderRadius: 6, fontSize: 13 }}>
            {error}
          </div>
        )}
        {info && (
          <div style={{ marginTop: 12, background: "#f0fdf4", color: "#166534", padding: "10px 12px", borderRadius: 6, fontSize: 13 }}>
            {info}
          </div>
        )}
      </div>
    </div>
  );
}
