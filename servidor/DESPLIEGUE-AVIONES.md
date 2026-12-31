# Despliegue ojo-aviones — Ojo Orbital Ciudadano v1.4 GRATIS

© 2026 Héctor Valencia. Sin llave ni secreto: solo despliega la función.

1. Supabase → proyecto compartido `consentidogs` → Edge Functions → Deploy new function (vía Editor).
2. Nombre: `ojo-aviones`.
3. Pega el código completo de `servidor/ojo-aviones/index.ts` (en el repo:
   `https://raw.githubusercontent.com/elthorvalencia-collab/ojo-orbital-ciudadano-app/main/servidor/ojo-aviones/index.ts`).
4. Verify JWT desactivado si la interfaz lo ofrece. Deploy.
5. Verifica `https://vweddychhwlahzvaeziw.supabase.co/functions/v1/ojo-aviones`:
   debe responder `"ok": true` con `total` y lista `aviones` (puede ser 0 si no hay
   aviones públicos en la zona ahorita; eso es honesto, no falla).

Mientras no esté desplegada, la app lo etiqueta «conectando» en web/iPhone y en
Android usa el puente nativo adsb.lol (ODbL 1.0 con crédito).
