# Qué sigue (honesto)

- Servidor compartido: ENCENDIDO en v1.4. Tablas `ojo_*` en el Supabase
  compartido `consentidogs` (esquema en `servidor/schema-ojo.sql`,
  idempotente, RLS sin acceso directo: solo funciones validadas).
  Funcionando: casos compartidos con permiso y moderación del dueño,
  liga de colonias, presencia/visitas y descargas reales en el panel 👑,
  anuncio desde el servidor y reclamo de dueño con PIN en servidor.
- Cuentas Google/Facebook: siguen etiquetadas «se encienden al publicar con
  servidor» hasta verificarlas sin registros duplicados (Meta en cuenta
  nueva con Yahoo; Gmail intacto). Cuenta local e invitado funcionan.
- Aviones: adsb.lol ODbL 1.0 conectado en Android (puente nativo); en web el navegador bloquea la lectura directa y se etiqueta por conectar. OpenSky exige permiso escrito aun gratis: borrador en lanzamiento/permisos.md, sin enviar.
- Barcos AIS: cobertura según receptores; puede salir vacío en la zona.
- Incendios FIRMS: capa v1.4 vía función servidor ojo-firms; la MAP_KEY vive solo como secreto FIRMS_MAP_KEY del servidor, nunca en la app ni el repo.
- Gratis público por orden de Héctor (2026-12-27): sin planes, precios ni cobro para nadie.
- Capas finas (calor por calle, lagunas, sargazo, metano): por confirmar
  hasta validar producto público y licencia.
- Dueño ya reclamado por Héctor con PIN (registro cerrado). Pendiente: confirmar cámara/voz/sensores en su Galaxy A25.
