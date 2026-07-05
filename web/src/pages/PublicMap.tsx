import { useEffect, useRef, useState, useCallback } from "react";
import type { FeatureCollection, Point as GeoJSONPoint } from "geojson";
import maplibregl from "maplibre-gl";
import "maplibre-gl/dist/maplibre-gl.css";
import { supabase } from "../lib/supabase";
import { aiEnabled, suggestIssueDetails } from "../lib/ai";
import type { Session } from "@supabase/supabase-js";

interface Point {
  id: string;
  title: string;
  lat: number;
  lon: number;
  severity: number;
  status: string;
  support_count: number;
  category_slug: string | null;
  locality: string | null;
  created_at: string;
}

interface Category {
  id: string;
  slug: string;
  name: string;
  icon: string | null;
}

const SEV_COLOR: Record<number, string> = {
  1: "#22c55e", 2: "#84cc16", 3: "#f59e0b", 4: "#f97316", 5: "#ef4444",
};
const SEV_LABEL: Record<number, string> = {
  1: "Very Low", 2: "Low", 3: "Medium", 4: "High", 5: "Critical",
};
const STATUS_COLOR: Record<string, string> = {
  reported: "#64748b", under_review: "#8b5cf6", assigned: "#3b82f6",
  in_progress: "#f59e0b", resolved: "#22c55e", closed: "#94a3b8",
};

const PANEL_W = 340;

export default function PublicMap({ session }: { session: Session | null | undefined }) {
  const container = useRef<HTMLDivElement>(null);
  const mapRef = useRef<maplibregl.Map | null>(null);
  const markerRef = useRef<maplibregl.Marker | null>(null);

  const [selected, setSelected] = useState<Point | null>(null);
  const [categories, setCategories] = useState<Category[]>([]);
  const [supportedIds, setSupportedIds] = useState<Set<string>>(new Set());

  // Report form state
  const [reportMode, setReportMode] = useState(false);
  const [pickedLoc, setPickedLoc] = useState<{ lat: number; lon: number } | null>(null);
  const [formOpen, setFormOpen] = useState(false);
  const [title, setTitle] = useState("");
  const [description, setDescription] = useState("");
  const [categoryId, setCategoryId] = useState("");
  const [severity, setSeverity] = useState(3);
  const [anonymous, setAnonymous] = useState(false);
  const [photos, setPhotos] = useState<File[]>([]);
  const [submitting, setSubmitting] = useState(false);
  const [submitError, setSubmitError] = useState<string | null>(null);
  const [supportBusy, setSupportBusy] = useState(false);
  const [selectedImages, setSelectedImages] = useState<string[]>([]);
  const [aiBusy, setAiBusy] = useState(false);

  // Load categories once
  useEffect(() => {
    supabase.from("issue_categories").select("id,slug,name,icon").then(({ data }) => {
      if (data) setCategories(data as Category[]);
    });
  }, []);

  // Load photos for the selected issue
  useEffect(() => {
    setSelectedImages([]);
    if (!selected) return;
    supabase
      .from("issue_images")
      .select("storage_path")
      .eq("issue_id", selected.id)
      .then(({ data }) => {
        if (!data) return;
        setSelectedImages(
          data.map((r: { storage_path: string }) =>
            supabase.storage.from("issues").getPublicUrl(r.storage_path).data.publicUrl
          )
        );
      });
  }, [selected?.id]);

  // Load user's existing supports
  useEffect(() => {
    if (!session?.user) return;
    supabase.from("issue_supports")
      .select("issue_id")
      .eq("user_id", session.user.id)
      .then(({ data }) => {
        if (data) setSupportedIds(new Set(data.map((r: { issue_id: string }) => r.issue_id)));
      });
  }, [session?.user?.id]);

  const loadIssues = useCallback(async (map: maplibregl.Map) => {
    const { data } = await supabase.from("issues_map").select("*").limit(2000);
    const points = (data ?? []) as Point[];
    const src = map.getSource("issues") as maplibregl.GeoJSONSource | undefined;
    const geojson: FeatureCollection = {
      type: "FeatureCollection",
      features: points.map((p) => ({
        type: "Feature",
        geometry: { type: "Point", coordinates: [p.lon, p.lat] },
        properties: { ...p },
      })),
    };
    if (src) {
      src.setData(geojson);
    }
    return geojson;
  }, []);

  useEffect(() => {
    if (!container.current) return;

    const map = new maplibregl.Map({
      container: container.current,
      style: {
        version: 8,
        sources: {
          osm: {
            type: "raster",
            tiles: ["https://tile.openstreetmap.org/{z}/{x}/{y}.png"],
            tileSize: 256,
            attribution: "&copy; OpenStreetMap contributors",
          },
        },
        layers: [{ id: "osm", type: "raster", source: "osm" }],
      },
      center: [78.4867, 17.385],
      zoom: 11,
    });

    mapRef.current = map;
    map.addControl(new maplibregl.NavigationControl(), "bottom-right");

    map.on("load", async () => {
      map.addSource("issues", {
        type: "geojson",
        cluster: true,
        clusterRadius: 40,
        data: { type: "FeatureCollection", features: [] },
      });

      map.addLayer({
        id: "clusters",
        type: "circle",
        source: "issues",
        filter: ["has", "point_count"],
        paint: {
          "circle-color": "#2563eb",
          "circle-opacity": 0.75,
          "circle-radius": ["step", ["get", "point_count"], 18, 10, 24, 30, 32],
        },
      });
      map.addLayer({
        id: "cluster-count",
        type: "symbol",
        source: "issues",
        filter: ["has", "point_count"],
        layout: { "text-field": "{point_count_abbreviated}", "text-size": 12 },
        paint: { "text-color": "#fff" },
      });
      map.addLayer({
        id: "issues-points",
        type: "circle",
        source: "issues",
        filter: ["!", ["has", "point_count"]],
        paint: {
          "circle-radius": ["+", 5, ["*", 2, ["get", "severity"]]],
          "circle-color": [
            "match", ["get", "severity"],
            1, SEV_COLOR[1], 2, SEV_COLOR[2], 3, SEV_COLOR[3],
            4, SEV_COLOR[4], 5, SEV_COLOR[5], "#999",
          ],
          "circle-stroke-color": "#fff",
          "circle-stroke-width": 2,
          "circle-opacity": 0.9,
        },
      });

      await loadIssues(map);

      map.on("click", "issues-points", (e) => {
        const f = e.features?.[0];
        if (!f) return;
        setSelected(f.properties as unknown as Point);
        setReportMode(false);
      });

      map.on("click", "clusters", (e) => {
        const f = e.features?.[0];
        if (!f) return;
        const src = map.getSource("issues") as maplibregl.GeoJSONSource;
        src.getClusterExpansionZoom(f.properties!.cluster_id as number).then((z) => {
          map.easeTo({ center: (f.geometry as GeoJSONPoint).coordinates as [number, number], zoom: z });
        });
      });

      map.on("mouseenter", "issues-points", () => (map.getCanvas().style.cursor = "pointer"));
      map.on("mouseleave", "issues-points", () => (map.getCanvas().style.cursor = ""));
      map.on("mouseenter", "clusters", () => (map.getCanvas().style.cursor = "pointer"));
      map.on("mouseleave", "clusters", () => (map.getCanvas().style.cursor = ""));
    });

    return () => { map.remove(); mapRef.current = null; };
  }, []);

  // Handle map click in report mode
  useEffect(() => {
    const map = mapRef.current;
    if (!map) return;

    function onMapClick(e: maplibregl.MapMouseEvent) {
      if (!reportMode || !mapRef.current) return;
      const { lng, lat } = e.lngLat;

      // Drop a temporary marker
      if (markerRef.current) markerRef.current.remove();
      const el = document.createElement("div");
      el.style.cssText = "width:20px;height:20px;background:#2563eb;border:3px solid #fff;border-radius:50%;box-shadow:0 2px 6px rgba(0,0,0,0.3)";
      markerRef.current = new maplibregl.Marker({ element: el })
        .setLngLat([lng, lat])
        .addTo(mapRef.current);

      setPickedLoc({ lat, lon: lng });
      setFormOpen(true);
    }

    map.on("click", onMapClick);
    return () => { map.off("click", onMapClick); };
  }, [reportMode]);

  // Cursor in report mode
  useEffect(() => {
    const map = mapRef.current;
    if (!map) return;
    if (reportMode) {
      map.getCanvas().style.cursor = "crosshair";
    } else {
      map.getCanvas().style.cursor = "";
    }
  }, [reportMode]);

  function cancelReport() {
    setReportMode(false);
    setFormOpen(false);
    setPickedLoc(null);
    setTitle(""); setDescription(""); setCategoryId(""); setSeverity(3); setAnonymous(false);
    setPhotos([]);
    setSubmitError(null);
    if (markerRef.current) { markerRef.current.remove(); markerRef.current = null; }
  }

  async function submitIssue() {
    if (!pickedLoc || !session?.user) return;
    if (!title.trim()) { setSubmitError("Title is required."); return; }
    setSubmitting(true); setSubmitError(null);

    const wkt = `POINT(${pickedLoc.lon} ${pickedLoc.lat})`;
    const { data: created, error } = await supabase
      .from("issues")
      .insert({
        reporter_id: session.user.id,
        is_anonymous: anonymous,
        title: title.trim(),
        description: description.trim(),
        category_id: categoryId || null,
        severity,
        location: wkt,
      })
      .select("id")
      .single();

    if (error || !created) {
      setSubmitting(false);
      setSubmitError(error?.message ?? "Failed to create issue.");
      return;
    }

    // Upload photos to storage + register in issue_images
    for (const file of photos) {
      const path = `${session.user.id}/${created.id}/${Date.now()}_${file.name.replace(/[^\w.\-]/g, "_")}`;
      const { error: upErr } = await supabase.storage.from("issues").upload(path, file);
      if (!upErr) {
        await supabase.from("issue_images").insert({
          issue_id: created.id,
          storage_path: path,
          uploaded_by: session.user.id,
        });
      }
    }

    setSubmitting(false);

    cancelReport();
    // Refresh map data
    if (mapRef.current) await loadIssues(mapRef.current);
  }

  async function aiAutofill() {
    if (!title.trim()) { setSubmitError("Enter a title first, then let AI fill the rest."); return; }
    setAiBusy(true); setSubmitError(null);
    try {
      const s = await suggestIssueDetails(title, description, categories.map((c) => c.slug));
      if (s) {
        const cat = categories.find((c) => c.slug === s.category_slug);
        if (cat) setCategoryId(cat.id);
        setSeverity(s.severity);
        if (s.improved_title) setTitle(s.improved_title);
      } else {
        setSubmitError("AI could not suggest details, please fill manually.");
      }
    } finally {
      setAiBusy(false);
    }
  }

  async function toggleSupport() {
    if (!selected || !session?.user) return;
    setSupportBusy(true);
    const { data, error } = await supabase.rpc("toggle_issue_support", { p_issue_id: selected.id });
    setSupportBusy(false);
    if (error) return;
    const newCount = data as number;
    const wasSupported = supportedIds.has(selected.id);
    setSupportedIds((prev) => {
      const next = new Set(prev);
      wasSupported ? next.delete(selected.id) : next.add(selected.id);
      return next;
    });
    setSelected((s) => s ? { ...s, support_count: newCount } : s);
  }

  const isSupported = selected ? supportedIds.has(selected.id) : false;

  return (
    <div style={{ position: "absolute", inset: 0 }}>
      {/* Map */}
      <div ref={container} style={{ width: "100%", height: "100%" }} />

      {/* Report button / mode banner */}
      {!formOpen && (
        <div style={{ position: "absolute", top: 12, left: 12, display: "flex", gap: 8, zIndex: 10 }}>
          {!reportMode ? (
            <button
              className="btn-primary"
              style={{ padding: "9px 16px", fontWeight: 600, boxShadow: "0 2px 8px rgba(0,0,0,0.2)" }}
              onClick={() => {
                if (!session) { window.location.href = "/sign-in"; return; }
                setReportMode(true);
                setSelected(null);
              }}
            >
              + Report Issue
            </button>
          ) : (
            <div style={{
              background: "#1e40af", color: "#fff", borderRadius: 8,
              padding: "9px 16px", fontWeight: 600, fontSize: 14,
              boxShadow: "0 2px 8px rgba(0,0,0,0.25)", display: "flex", gap: 12, alignItems: "center",
            }}>
              📍 Click on the map to pin the issue location
              <button
                style={{ background: "rgba(255,255,255,0.2)", color: "#fff", padding: "3px 10px", fontSize: 13 }}
                onClick={cancelReport}
              >
                Cancel
              </button>
            </div>
          )}
        </div>
      )}

      {/* Issue detail panel */}
      {selected && !formOpen && (
        <aside style={{
          position: "absolute", top: 12, right: 12, width: PANEL_W,
          background: "#fff", borderRadius: 10, boxShadow: "0 4px 20px rgba(0,0,0,0.15)",
          overflow: "hidden", zIndex: 10,
        }}>
          {/* Header */}
          <div style={{ padding: "12px 14px", borderBottom: "1px solid var(--border)", display: "flex", justifyContent: "space-between", alignItems: "flex-start" }}>
            <div style={{ flex: 1, marginRight: 8 }}>
              <h3 style={{ margin: 0, fontSize: 15, lineHeight: 1.3 }}>{selected.title}</h3>
              {selected.locality && <p style={{ fontSize: 12, color: "var(--text)", marginTop: 2 }}>{selected.locality}</p>}
            </div>
            <button onClick={() => setSelected(null)} style={{ background: "none", color: "var(--text)", fontSize: 18, padding: 0, lineHeight: 1 }}>×</button>
          </div>

          {/* Badges */}
          <div style={{ padding: "10px 14px", display: "flex", gap: 6, flexWrap: "wrap", borderBottom: "1px solid var(--border)" }}>
            <span style={{
              background: STATUS_COLOR[selected.status] + "22",
              color: STATUS_COLOR[selected.status],
              padding: "3px 8px", borderRadius: 4, fontSize: 12, fontWeight: 600,
            }}>
              {selected.status.replace(/_/g, " ")}
            </span>
            <span style={{
              background: SEV_COLOR[selected.severity] + "22",
              color: SEV_COLOR[selected.severity],
              padding: "3px 8px", borderRadius: 4, fontSize: 12, fontWeight: 600,
            }}>
              Sev {selected.severity} — {SEV_LABEL[selected.severity]}
            </span>
            {selected.category_slug && (
              <span style={{ background: "var(--surface)", color: "var(--text)", padding: "3px 8px", borderRadius: 4, fontSize: 12 }}>
                {selected.category_slug.replace(/_/g, " ")}
              </span>
            )}
          </div>

          {/* Photos */}
          {selectedImages.length > 0 && (
            <div style={{ padding: "10px 14px", display: "flex", gap: 8, overflowX: "auto", borderBottom: "1px solid var(--border)" }}>
              {selectedImages.map((url) => (
                <a key={url} href={url} target="_blank" rel="noreferrer">
                  <img
                    src={url}
                    alt="Issue photo"
                    style={{ width: 90, height: 90, objectFit: "cover", borderRadius: 6, border: "1px solid var(--border)", flexShrink: 0 }}
                  />
                </a>
              ))}
            </div>
          )}

          {/* Meta */}
          <div style={{ padding: "10px 14px", fontSize: 12, color: "var(--text)", borderBottom: "1px solid var(--border)" }}>
            Filed {new Date(selected.created_at).toLocaleDateString("en-IN", { day: "numeric", month: "short", year: "numeric" })}
          </div>

          {/* Support */}
          <div style={{ padding: "12px 14px", display: "flex", alignItems: "center", gap: 12 }}>
            <button
              className={isSupported ? "btn-primary" : "btn-ghost"}
              style={{ display: "flex", alignItems: "center", gap: 6, fontWeight: 600 }}
              disabled={!session || supportBusy}
              onClick={toggleSupport}
              title={session ? (isSupported ? "Remove support" : "Support this issue") : "Sign in to support"}
            >
              {supportBusy ? "..." : isSupported ? "▲ Supported" : "▲ Support"}
            </button>
            <span style={{ fontSize: 14, fontWeight: 600, color: "var(--text-h)" }}>
              {selected.support_count} {selected.support_count === 1 ? "support" : "supports"}
            </span>
            {!session && <span style={{ fontSize: 12, color: "var(--text)" }}>— sign in to vote</span>}
          </div>
        </aside>
      )}

      {/* Report form */}
      {formOpen && pickedLoc && (
        <div style={{
          position: "absolute", top: 0, right: 0, bottom: 0, width: Math.min(PANEL_W + 20, window.innerWidth),
          background: "#fff", boxShadow: "-4px 0 24px rgba(0,0,0,0.15)", zIndex: 20,
          display: "flex", flexDirection: "column", overflow: "hidden",
        }}>
          <div style={{ padding: "14px 16px", borderBottom: "1px solid var(--border)", display: "flex", justifyContent: "space-between", alignItems: "center" }}>
            <h2 style={{ margin: 0, fontSize: 16 }}>Report a Civic Issue</h2>
            <button style={{ background: "none", fontSize: 20, padding: 0, color: "var(--text)" }} onClick={cancelReport}>×</button>
          </div>
          <div style={{ flex: 1, overflowY: "auto", padding: 16, display: "flex", flexDirection: "column", gap: 14 }}>
            <div style={{ background: "var(--accent-bg)", borderRadius: 6, padding: "8px 12px", fontSize: 13, color: "var(--accent)" }}>
              📍 Location pinned at {pickedLoc.lat.toFixed(5)}, {pickedLoc.lon.toFixed(5)}
            </div>

            <label style={{ display: "flex", flexDirection: "column", gap: 4 }}>
              <span style={{ fontSize: 13, fontWeight: 600, color: "var(--text-h)" }}>Title *</span>
              <input
                placeholder="e.g. Deep pothole on MG Road near bus stop"
                value={title} onChange={(e) => setTitle(e.target.value)}
                maxLength={120}
              />
            </label>

            <label style={{ display: "flex", flexDirection: "column", gap: 4 }}>
              <span style={{ fontSize: 13, fontWeight: 600, color: "var(--text-h)" }}>Description</span>
              <textarea
                placeholder="Additional details, how long it has existed, impact..."
                value={description} onChange={(e) => setDescription(e.target.value)}
                rows={3}
                style={{ resize: "vertical" }}
              />
            </label>

            {aiEnabled && (
              <button
                onClick={aiAutofill}
                disabled={aiBusy || !title.trim()}
                style={{
                  background: "linear-gradient(90deg,#7c3aed,#2563eb)", color: "#fff",
                  fontWeight: 600, fontSize: 13, padding: "9px 0",
                }}
              >
                {aiBusy ? "Thinking…" : "✨ Auto-fill category & severity with AI"}
              </button>
            )}

            <label style={{ display: "flex", flexDirection: "column", gap: 4 }}>
              <span style={{ fontSize: 13, fontWeight: 600, color: "var(--text-h)" }}>Category</span>
              <select value={categoryId} onChange={(e) => setCategoryId(e.target.value)}>
                <option value="">— Select category —</option>
                {categories.map((c) => (
                  <option key={c.id} value={c.id}>{c.name}</option>
                ))}
              </select>
            </label>

            <div>
              <span style={{ fontSize: 13, fontWeight: 600, color: "var(--text-h)", display: "block", marginBottom: 8 }}>
                Severity — {SEV_LABEL[severity]}
              </span>
              <div style={{ display: "flex", gap: 6 }}>
                {([1, 2, 3, 4, 5] as const).map((s) => (
                  <button
                    key={s}
                    onClick={() => setSeverity(s)}
                    style={{
                      flex: 1, padding: "6px 0", fontSize: 13, fontWeight: 600,
                      background: severity === s ? SEV_COLOR[s] : "var(--surface)",
                      color: severity === s ? "#fff" : "var(--text)",
                      border: `1px solid ${severity === s ? SEV_COLOR[s] : "var(--border)"}`,
                    }}
                  >
                    {s}
                  </button>
                ))}
              </div>
            </div>

            <div>
              <span style={{ fontSize: 13, fontWeight: 600, color: "var(--text-h)", display: "block", marginBottom: 6 }}>
                Photos {photos.length > 0 && `(${photos.length})`}
              </span>
              <label
                style={{
                  display: "flex", alignItems: "center", justifyContent: "center",
                  border: "2px dashed var(--border)", borderRadius: 8, padding: "14px 0",
                  cursor: "pointer", fontSize: 13, color: "var(--text)", gap: 6,
                }}
              >
                📷 Add photos of the issue
                <input
                  type="file" accept="image/*" multiple
                  style={{ display: "none" }}
                  onChange={(e) => {
                    const files = Array.from(e.target.files ?? []);
                    setPhotos((prev) => [...prev, ...files].slice(0, 5));
                    e.target.value = "";
                  }}
                />
              </label>
              {photos.length > 0 && (
                <div style={{ display: "flex", gap: 8, marginTop: 8, flexWrap: "wrap" }}>
                  {photos.map((f, i) => (
                    <div key={i} style={{ position: "relative" }}>
                      <img
                        src={URL.createObjectURL(f)}
                        alt={f.name}
                        style={{ width: 64, height: 64, objectFit: "cover", borderRadius: 6, border: "1px solid var(--border)" }}
                      />
                      <button
                        onClick={() => setPhotos((prev) => prev.filter((_, j) => j !== i))}
                        style={{
                          position: "absolute", top: -6, right: -6, width: 18, height: 18,
                          borderRadius: "50%", background: "var(--danger)", color: "#fff",
                          fontSize: 11, lineHeight: "18px", padding: 0, textAlign: "center",
                        }}
                      >×</button>
                    </div>
                  ))}
                </div>
              )}
            </div>

            <label style={{ display: "flex", alignItems: "center", gap: 8, cursor: "pointer" }}>
              <input
                type="checkbox"
                checked={anonymous}
                onChange={(e) => setAnonymous(e.target.checked)}
                style={{ width: "auto", accentColor: "var(--accent)" }}
              />
              <span style={{ fontSize: 13 }}>Report anonymously</span>
            </label>

            {submitError && (
              <div style={{ background: "#fef2f2", color: "var(--danger)", padding: "8px 12px", borderRadius: 6, fontSize: 13 }}>
                {submitError}
              </div>
            )}
          </div>
          <div style={{ padding: "12px 16px", borderTop: "1px solid var(--border)", display: "flex", gap: 8 }}>
            <button className="btn-ghost" style={{ flex: 1 }} onClick={cancelReport}>Cancel</button>
            <button
              className="btn-primary"
              style={{ flex: 2, fontWeight: 600 }}
              disabled={submitting || !title.trim()}
              onClick={submitIssue}
            >
              {submitting ? "Submitting…" : "Submit Report"}
            </button>
          </div>
        </div>
      )}

      {/* Legend */}
      {!formOpen && (
        <div style={{
          position: "absolute", bottom: 48, left: 12,
          background: "rgba(255,255,255,0.95)", borderRadius: 8, padding: "8px 12px",
          boxShadow: "0 2px 8px rgba(0,0,0,0.12)", fontSize: 12, zIndex: 10,
        }}>
          <div style={{ fontWeight: 600, marginBottom: 4, color: "var(--text-h)" }}>Severity</div>
          {([1, 2, 3, 4, 5] as const).map((s) => (
            <div key={s} style={{ display: "flex", alignItems: "center", gap: 6, marginBottom: 2 }}>
              <span style={{ width: 10, height: 10, borderRadius: "50%", background: SEV_COLOR[s], display: "inline-block" }} />
              <span style={{ color: "var(--text)" }}>{s} — {SEV_LABEL[s]}</span>
            </div>
          ))}
        </div>
      )}
    </div>
  );
}
