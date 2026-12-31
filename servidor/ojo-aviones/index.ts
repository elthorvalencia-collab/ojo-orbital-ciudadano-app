// OJO ORBITAL CIUDADANO — función servidor ojo-aviones (Supabase Edge Function)
// © 2026 Héctor Valencia. App gratuita pública.
//
// Proxy propio para que web, iPhone y Android vean los mismos aviones:
// lee adsb.lol (datos ADS-B públicos, licencia ODbL 1.0 con crédito),
// zona Tampico / Ciudad Madero / Altamira (radio 80 nm), caché 60 s y
// límite por IP. Sin llave ni secreto. Nunca se inventan aviones.
// Despliegue: ver servidor/DESPLIEGUE-AVIONES.md

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
};
const LAT = 22.27, LON = -97.85, RADIO_NM = 80;
const CACHE_MS = 60 * 1000;
let cache: { at: number; body: string } | null = null;
const hits = new Map<string, number[]>();

function json(obj: unknown, status = 200): Response {
  return new Response(JSON.stringify(obj), {
    status,
    headers: { ...CORS, "Content-Type": "application/json; charset=utf-8" },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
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
  try {
    const r = await fetch(
      `https://api.adsb.lol/v2/point/${LAT}/${LON}/${RADIO_NM}`,
      {
        headers: {
          "User-Agent":
            "OjoOrbitalCiudadano/1.4 (gratis publico; datos adsb.lol ODbL)",
        },
        signal: AbortSignal.timeout(12000),
      },
    );
    if (!r.ok) throw new Error("http " + r.status);
    const d = await r.json();
    const aviones = (d.ac || []).filter((a: any) => a.lat && a.lon).map((
      a: any,
    ) => ({
      vuelo: (a.flight || "").trim(),
      matricula: a.r || "",
      lat: a.lat,
      lon: a.lon,
      altM: a.alt_baro === "ground"
        ? 0
        : Math.round((a.alt_baro || 0) * 0.3048),
      enTierra: a.alt_baro === "ground",
      velocidadKmh: a.gs ? Math.round(a.gs * 1.852) : null,
      rumbo: a.track ?? null,
    }));
    const body = JSON.stringify({
      ok: true,
      fuente: "adsb.lol (ADS-B público)",
      credito:
        "Datos de aviones: adsb.lol, licencia ODbL 1.0. Posiciones de receptores voluntarios; puede haber huecos.",
      zona: "Tampico, Ciudad Madero y Altamira y alrededores",
      actualizado: new Date().toISOString(),
      total: aviones.length,
      aviones,
      ac: aviones,
    });
    cache = { at: now, body };
    return new Response(body, {
      headers: { ...CORS, "Content-Type": "application/json; charset=utf-8" },
    });
  } catch (_e) {
    return json({
      ok: false,
      error: "adsb",
      mensaje:
        "adsb.lol no respondió ahorita; se reintenta en un minuto. No se inventan aviones.",
    }, 502);
  }
});
