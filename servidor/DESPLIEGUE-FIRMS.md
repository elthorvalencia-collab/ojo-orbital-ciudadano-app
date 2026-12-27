# Despliegue ojo-firms (incendios NASA FIRMS) — pasos para el navegador

© 2026 Héctor Valencia. Proyecto Supabase compartido ya existente: `consentidogs`
(no crear otro, no tocar tablas ni funciones de otros proyectos).

La MAP_KEY gratuita de Héctor ya llegó a su correo Yahoo
(asunto «NASA FIRMS: Map key»). La llave se lee de ese correo y se pega
SOLO en el secreto del servidor. Nunca se reporta en chat, nunca va en
código, repo ni app.

## Paso 1 — Crear el secreto
1. Supabase → proyecto `consentidogs` → **Edge Functions** → **Secrets**
   (o Project Settings → Edge Functions → Secrets, según la interfaz).
2. **Add new secret**: nombre exacto `FIRMS_MAP_KEY`, valor = la llave del
   correo Yahoo de Héctor «NASA FIRMS: Map key» (copiarla de ese correo,
   sin mostrarla en ningún reporte).
3. Guardar.

## Paso 2 — Crear la función
1. Supabase → **Edge Functions** → **Deploy a new function** →
   **Via Editor** (crear desde el editor).
2. Nombre exacto: `ojo-firms`.
3. Borrar el código de ejemplo y pegar completo el código de
   `servidor/ojo-firms/index.ts` (también publicado en el repo en
   `servidor/ojo-firms/index.ts`; no contiene ninguna llave).
4. Si la interfaz ofrece **Verify JWT / Enforce JWT verification**,
   dejarlo **desactivado** para esta función: la app la llama con la clave
   publicable y la función solo devuelve datos públicos de incendios con
   caché y límite por IP. (Si no se puede desactivar, la app ya manda
   `apikey` y `Authorization: Bearer` con la clave publicable.)
5. **Deploy**.

## Paso 3 — Verificar (sin revelar la llave)
Abrir o consultar:
`https://vweddychhwlahzvaeziw.supabase.co/functions/v1/ojo-firms`

Respuesta esperada: JSON con `"ok": true`, `"fuente": "NASA FIRMS…"`,
`"total": N` y `"focos": [...]` (puede ser lista vacía = sin incendios
detectados ahorita; eso también es éxito). Si responde
`"error": "conectando"`, falta el secreto del Paso 1. Si responde
`"error": "firms"`, la llave o FIRMS falló: revisar que el secreto se
pegó completo, sin espacios.

Después abrir la app → Escudo del Golfo → «🔥 Incendios por satélite»:
debe listar focos o decir «Sin incendios detectados ahorita», ya sin el
aviso «conectando». En el mapa, botón «🔥 Incendios» pinta los focos.

## Qué hace la función
- Consulta FIRMS API oficial `/api/area/csv/` con VIIRS_SNPP_NRT y
  VIIRS_NOAA20_NRT, bbox `-98.6,21.4,-97.0,23.2` (Tampico/Madero/
  Altamira y alrededores), últimos 2 días.
- Caché de 15 minutos y límite de 30 peticiones/minuto por IP, para
  cuidar la cuota gratuita de la llave.
- Devuelve JSON limpio con crédito NASA FIRMS/LANCE y errores honestos.
