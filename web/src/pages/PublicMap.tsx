import { useEffect, useRef, useState } from "react";
import maplibregl from "maplibre-gl";
import "maplibre-gl/dist/maplibre-gl.css";
import { supabase } from "../lib/supabase";

interface Point {
  id: string;
  title: string;
  lat: number;
  lon: number;
  severity: number;
  status: string;
  support_count: number;
  category_slug: string | null;
}

const SEVERITY_COLOR: Record<number, string> = {
  1: "#4caf50", 2: "#8bc34a", 3: "#ffc107", 4: "#ff9800", 5: "#f44336",
};

export default function PublicMap() {
  const container = useRef<HTMLDivElement>(null);
  const [selected, setSelected] = useState<Point | null>(null);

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

    map.on("load", async () => {
      const { data } = await supabase
        .from("issues_map")
        .select("*")
        .limit(1000);

      const points = (data ?? []) as Point[];

      map.addSource("issues", {
        type: "geojson",
        cluster: true,
        clusterRadius: 40,
        data: {
          type: "FeatureCollection",
          features: points.map((p) => ({
            type: "Feature",
            geometry: { type: "Point", coordinates: [p.lon, p.lat] },
            properties: { ...p },
          })),
        },
      });

      map.addLayer({
        id: "clusters",
        type: "circle",
        source: "issues",
        filter: ["has", "point_count"],
        paint: {
          "circle-color": "#1e88e5",
          "circle-opacity": 0.7,
          "circle-radius": ["step", ["get", "point_count"], 16, 10, 22, 30, 30],
        },
      });

      map.addLayer({
        id: "cluster-count",
        type: "symbol",
        source: "issues",
        filter: ["has", "point_count"],
        layout: {
          "text-field": "{point_count_abbreviated}",
          "text-size": 12,
        },
        paint: { "text-color": "#fff" },
      });

      map.addLayer({
        id: "issues-points",
        type: "circle",
        source: "issues",
        filter: ["!", ["has", "point_count"]],
        paint: {
          "circle-radius": ["+", 4, ["*", 2, ["get", "severity"]]],
          "circle-color": [
            "match",
            ["get", "severity"],
            1, SEVERITY_COLOR[1],
            2, SEVERITY_COLOR[2],
            3, SEVERITY_COLOR[3],
            4, SEVERITY_COLOR[4],
            5, SEVERITY_COLOR[5],
            "#999",
          ],
          "circle-stroke-color": "#fff",
          "circle-stroke-width": 1.5,
        },
      });

      map.on("click", "issues-points", (e) => {
        const f = e.features?.[0];
        if (!f) return;
        setSelected(f.properties as unknown as Point);
      });
      map.on("mouseenter", "issues-points", () => (map.getCanvas().style.cursor = "pointer"));
      map.on("mouseleave", "issues-points", () => (map.getCanvas().style.cursor = ""));

      map.on("click", "clusters", (e) => {
        const f = e.features?.[0];
        if (!f) return;
        const src = map.getSource("issues") as maplibregl.GeoJSONSource;
        src.getClusterExpansionZoom(f.properties!.cluster_id as number).then((z) => {
          map.easeTo({ center: (f.geometry as GeoJSON.Point).coordinates as [number, number], zoom: z });
        });
      });
    });

    return () => map.remove();
  }, []);

  return (
    <div style={{ position: "absolute", inset: 0 }}>
      <div ref={container} style={{ width: "100%", height: "100%" }} />
      {selected && (
        <aside
          style={{
            position: "absolute",
            top: 16, right: 16, width: 320,
            background: "#fff", padding: 16, borderRadius: 8,
            boxShadow: "0 2px 8px rgba(0,0,0,0.15)",
          }}
        >
          <button
            onClick={() => setSelected(null)}
            style={{ float: "right", border: "none", background: "none", cursor: "pointer" }}
          >×</button>
          <h3 style={{ margin: 0 }}>{selected.title}</h3>
          <p style={{ margin: "8px 0", fontSize: 13 }}>
            {selected.status} · severity {selected.severity} · {selected.support_count} supports
          </p>
          {selected.category_slug && <em>{selected.category_slug}</em>}
        </aside>
      )}
    </div>
  );
}
