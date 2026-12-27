-- Ojo Orbital Ciudadano — esquema ojo_* para servidor compartido (NO aplicado aún)
-- © 2026 Héctor Valencia. Aplicar solo con aprobación y probar en vivo.
create table if not exists public.ojo_casos (
  id uuid primary key default gen_random_uuid(),
  creado_en timestamptz not null default now(),
  fecha timestamptz not null,
  descripcion text not null,
  zona text,
  lat_aprox numeric(6,2), lon_aprox numeric(7,2),
  veredicto text check (veredicto in ('explicado','probable','sin explicación todavía')),
  hipotesis jsonb, huella text, moderado boolean default false
);
create table if not exists public.ojo_config (
  id int primary key check (id = 1),
  anuncio text default '', precios jsonb default '{"gratis":0,"vecino":29,"familia":49,"escuela":149}',
  pago text default 'por confirmar'
);
alter table public.ojo_casos enable row level security;
alter table public.ojo_config enable row level security;
-- Políticas públicas de lectura se definen al activar, tras probar roles.
