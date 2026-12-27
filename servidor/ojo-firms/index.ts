// OJO ORBITAL CIUDADANO — función servidor ojo-firms (Supabase Edge Function)
// © 2026 Héctor Valencia. App gratuita pública.
//
// La MAP_KEY de NASA FIRMS vive SOLO como secreto del servidor
// (FIRMS_MAP_KEY). Nunca va en la app, el repo ni el chat.
// Consulta focos de calor VIIRS (Suomi-NPP + NOAA-20) en la zona
// Tampico / Ciudad Madero / Altamira y devuelve JSON limpio con crédito.
// API oficial: https://firms.modaps.eosdis.nasa.gov/api/area/
// Despliegue: ver servidor/DESPLIEGUE-FIRMS.md

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
};

// Zona acotada: Tampico, Ciudad Madero y Altamira con alrededores.
// Formato FIRMS: west,south,east,north
const BBOX = "-98.6,21.4,-97.0,23.2";
const CENTRO = { lat: 22.27, lon: -97.85 };
const FUENTES = ["VIIRS_SNPP_NRT", "VIIRS_NOAA20_NRT"];
const DIAS = 2; // hoy y ayer (máximo FIRMS: 5)
const CACHE_MS = 15 * 60 * 1000;
const MAX_FOCOS = 200;

let cache: { at: number; body: string } | null = null;
const hits = new Map<string, number[]>();

function json(obj: unknown, status = 200): Response {
  return new Response(JSON.stringify(obj), {
    status,
    headers: { ...CORS, "Content-Type": "application/json; charset=utf-8" },
  });
}

function distKm(lat: number, lon: number): number {
  const r = Math.PI / 180;
  const dLat = (lat - CENTRO.lat) * r;
  const dLon = (lon - CENTRO.lon) * r;
  const a = Math.sin(dLat / 2) ** 2 +
    Math.cos(CENTRO.lat * r) * Math.cos(lat * r) * Math.sin(dLon / 2) ** 2;
  return Math.round(6371 * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a)));
}

interface Foco {
  lat: number;
  lon: number;
  fecha: string;
  horaUTC: string;
  satelite: string;
  confianza: string;
  frp: number | null;
  brilloK: number | null;
  distKm: number;
}

function parseCsv(text: string): Foco[] {
  const lines = text.trim().split(/\r?\n/);
  if (lines.length < 2) return [];
  const head = lines[0].split(",").map((h) => h.trim());
  const idx = (name: string) => head.indexOf(name);
  const iLat = idx("latitude"), iLon = idx("longitude");
  const iDate = idx("acq_date"), iTime = idx("acq_time");
  const iSat = idx("satellite"), iConf = idx("confidence");
  const iFrp = idx("frp"), iBright = idx("bright_ti4");
  if (iLat < 0 || iLon < 0) return [];
  const out: Foco[] = [];
  for (const line of lines.slice(1)) {
    const c = line.split(",");
    const lat = parseFloat(c[iLat]), lon = parseFloat(c[iLon]);
    if (!isFinite(lat) || !isFinite(lon)) continue;
    const t = (c[iTime] || "").padStart(4, "0");
    out.push({
      lat,
      lon,
      fecha: c[iDate] || "",
      horaUTC: t.slice(0, 2) + ":" + t.slice(2, 4),
      satelite: c[iSat] || "VIIRS",
      confianza: c[iConf] || "",
      frp: iFrp >= 0 && isFinite(parseFloat(c[iFrp]))
        ? parseFloat(c[iFrp])
        : null,
      brilloK: iBright >= 0 && isFinite(parseFloat(c[iBright]))
        ? parseFloat(c[iBright])
        : null,
      distKm: distKm(lat, lon),
    });
  }
  return out;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });

  // Límite simple por IP: 30 peticiones por minuto.
  const ip = req.headers.get("x-forwarded-for")?.split(",")[0]?.trim() ||
    "desconocida";
  const now = Date.now();
  const recent = (hits.get(ip) || []).filter((t) => now - t < 60_000);
  if (recent.length >= 30) {
    return json({
      ok: false,
      error: "limite",
      mensaje: "Demasiadas consultas seguidas; espera un minuto.",
    }, 429);
  }
  recent.push(now);
  hits.set(ip, recent);

  if (cache && now - cache.at < CACHE_MS) {
    return new Response(cache.body, {
      headers: { ...CORS, "Content-Type": "application/json; charset=utf-8" },
    });
  }

  const key = Deno.env.get("FIRMS_MAP_KEY");
  if (!key) {
    return json({
      ok: false,
      error: "conectando",
      mensaje:
        "Capa de incendios conectando: falta el secreto FIRMS_MAP_KEY en el servidor.",
    }, 503);
  }

  try {
    const focos: Foco[] = [];
    const errores: string[] = [];
    for (const fuente of FUENTES) {
      const url =
        `https://firms.modaps.eosdis.nasa.gov/api/area/csv/${key}/${fuente}/${BBOX}/${DIAS}`;
      const r = await fetch(url, { signal: AbortSignal.timeout(15000) });
      const text = await r.text();
      if (!r.ok || /^invalid/i.test(text.trim())) {
        errores.push(fuente);
        continue;
      }
      focos.push(...parseCsv(text));
    }
    if (errores.length === FUENTES.length) {
      return json({
        ok: false,
        error: "firms",
        mensaje:
          "NASA FIRMS no respondió bien ahorita; se reintenta en unos minutos. No se inventan focos.",
      }, 502);
    }
    // Sin duplicados exactos, más cercanos primero.
    const seen = new Set<string>();
    const limpios = focos
      .filter((f) => {
        const k = `${f.lat},${f.lon},${f.fecha},${f.horaUTC},${f.satelite}`;
        if (seen.has(k)) return false;
        seen.add(k);
        return true;
      })
      .sort((a, b) => a.distKm - b.distKm)
      .slice(0, MAX_FOCOS);

    const body = JSON.stringify({
      ok: true,
      fuente: "NASA FIRMS (VIIRS Suomi-NPP y NOAA-20, casi en tiempo real)",
      credito:
        "Datos: NASA FIRMS / LANCE, NASA EOSDIS. Detección por satélite: un foco de calor no siempre es incendio confirmado; la autoridad local manda.",
      zona: "Tampico, Ciudad Madero y Altamira y alrededores",
      dias: DIAS,
      actualizado: new Date().toISOString(),
      total: limpios.length,
      focos: limpios,
    });
    cache = { at: now, body };
    return new Response(body, {
      headers: { ...CORS, "Content-Type": "application/json; charset=utf-8" },
    });
  } catch (_e) {
    return json({
      ok: false,
      error: "red",
      mensaje:
        "No se pudo consultar NASA FIRMS ahorita; se reintenta en unos minutos. No se inventan focos.",
    }, 502);
  }
});
