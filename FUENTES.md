# Fuentes, licencias y límites — verificadas 2026-12-27

| Fuente | Uso | Crédito / licencia | Límite honesto |
|---|---|---|---|
| CelesTrak | Datos orbitales TLE (estaciones, Starlink, GPS, clima, ciencia) | Datos del gobierno de EE. UU. vía CelesTrak / Dr. T.S. Kelso | Posición calculada SGP4 en el celular, no GPS en vivo. Caché 2 h. Semilla ISS/Tiangong 26-dic-2026 si no hay internet. |
| Open-Meteo | Clima, aire, mar | CC BY 4.0 · Weather data by Open-Meteo.com | Gratis no comercial con límites diarios; la app es gratis pública. |
| OpenStreetMap | Mapa base | © colaboradores de OpenStreetMap, ODbL | Tiles públicos con uso justo. |
| RainViewer | Radar de lluvia | Weather data by RainViewer | Uso personal/comunitario, últimas 2 h, zoom máx 7. No es pronóstico. |
| NASA GIBS/ESDIS | GOES GeoColor, Sentinel/Landsat vía Worldview | Reconocimiento a NASA GIBS, parte de ESDIS | Con retraso; foto de pasada, no en vivo. |
| NASA/JPL NeoWs + APOD | Asteroides, foto del día | Crédito según cada imagen | Llave DEMO con límite diario; APOD puede tener derechos del autor. |
| USGS | Sismos | Credit: U.S. Geological Survey, dominio público | Referencia oficial en México: SSN. |
| adsb.lol | Aviones ADS-B | ODbL 1.0, crédito a adsb.lol | Sin llave (500/día por IP); navegador bloquea lectura directa (CORS), Android usa puente nativo. OpenSky no se usa: exige permiso escrito para producto en vivo. |
| Open Waters AIS | Barcos | Uso personal, crédito por fuente | Cobertura depende de receptores; puede salir vacío en la zona. |
| SMN/CONAGUA/CENAPRED | Avisos oficiales | Gobierno de México | Solo enlaces oficiales; la app no los sustituye. |
| NASA en vivo | Ventana a la Estación Espacial | Transmisión oficial NASA | Pantalla negra = lado nocturno. Sin respaldo implícito. |

Arte de portada/secciones: ilustración fotorrealista original © 2026 Héctor
Valencia (no es fotografía real de la estación sobre Tampico).
| Supabase compartido (consentidogs) | Casos compartidos, liga, presencia, configuración | Servidor propio de Héctor, tablas ojo_* | Solo funciones validadas; zona aproximada, sin datos personales; dueño ve totales con PIN. |
- Incendios: NASA FIRMS / LANCE (NASA EOSDIS), focos de calor VIIRS Suomi-NPP y NOAA-20 casi en tiempo real, consultados por la función servidor `ojo-firms`. La MAP_KEY gratuita del dueño vive solo como secreto del servidor (`FIRMS_MAP_KEY`), nunca en la app ni en este repo. Un foco de calor no siempre es incendio confirmado.

- Aviones: adsb.lol (ODbL 1.0) vía función servidor `ojo-aviones`, caché 60 s.
- Barcos: Open Waters AIS, gratis no comercial, crédito por fuente; sin cobertura confirmada hoy en Tampico/Altamira (verificado 2026-12-30: 0 barcos en la zona; la fuente sí responde en otras zonas).
- QR de tarjetas: QRCode.js (MIT) incluido en la app, genera el QR en el celular sin internet.
