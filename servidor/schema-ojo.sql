-- Ojo Orbital Ciudadano v1.1 — tablas ojo_* en el servidor Supabase
-- COMPARTIDO ya existente de Héctor Valencia (proyecto consentidogs, el
-- mismo de taller_* / espejo_* / archivo_* / expediente_*). No crea servidor
-- nuevo y no toca ninguna tabla de las otras apps. Idempotente: se puede
-- correr de nuevo sin borrar datos. © 2026 Héctor Valencia.
-- Pegar completo en Supabase > SQL Editor > Run.
--
-- Seguridad: RLS activado y SIN acceso directo anon/authenticated a ninguna
-- tabla ojo_*. Todo pasa por funciones ojo_* (security definer) con
-- validación: nadie lee hashes, dispositivos ni datos sensibles desde la
-- app; el público solo ve casos visibles, liga (apodo/colonia/puntos) y
-- configuración pública. El dueño ve solo TOTALES con su PIN (bcrypt vía
-- pgcrypto). Reclamo de dueño atómico y de una sola vez: al crear el PIN
-- el registro se cierra. Casos: zona aproximada (lat/lon redondeados a 2
-- decimales en el servidor), sin video ni datos personales, límite diario
-- por dispositivo y moderación solo con PIN del dueño.
-- Nota: en Supabase pgcrypto vive en el esquema extensions.

create extension if not exists pgcrypto;

create table if not exists public.ojo_dueno (
  id integer primary key check (id = 1),
  pin_hash text not null,
  creado timestamptz not null default now()
);
create table if not exists public.ojo_presencia (
  dispositivo text primary key check (char_length(dispositivo) between 8 and 64),
  nombre text check (nombre is null or char_length(nombre) <= 40),
  metodo text not null default 'invitado'
    check (metodo in ('invitado','pin','whatsapp','google','facebook')),
  primera_visita timestamptz not null default now(),
  ultima_visita timestamptz not null default now(),
  visitas integer not null default 1 check (visitas >= 1)
);
create table if not exists public.ojo_casos (
  id uuid primary key default gen_random_uuid(),
  creado_en timestamptz not null default now(),
  fecha timestamptz not null,
  descripcion text not null check (char_length(descripcion) between 3 and 600),
  zona text check (zona is null or char_length(zona) <= 80),
  lat_aprox numeric(6,2), lon_aprox numeric(7,2),
  veredicto text not null
    check (veredicto in ('explicado','probable','sin explicación todavía')),
  hipotesis jsonb,
  huella text check (huella is null or huella ~ '^[0-9a-f]{64}$'),
  apodo text check (apodo is null or char_length(apodo) <= 40),
  colonia text check (colonia is null or char_length(colonia) <= 60),
  dispositivo text check (dispositivo is null or char_length(dispositivo) between 8 and 64),
  estado text not null default 'visible' check (estado in ('visible','oculto'))
);
create index if not exists ojo_casos_fecha_idx
  on public.ojo_casos (estado, fecha desc);
create table if not exists public.ojo_config (
  id integer primary key check (id = 1),
  anuncio text not null default '' check (char_length(anuncio) <= 300),
  precios jsonb not null
    default '{"gratis":0,"vecino":29,"familia":49,"escuela":149}'::jsonb,
  pago text not null default 'por confirmar' check (char_length(pago) <= 200),
  actualizado timestamptz not null default now()
);
insert into public.ojo_config (id) values (1) on conflict (id) do nothing;
create table if not exists public.ojo_liga (
  dispositivo text primary key check (char_length(dispositivo) between 8 and 64),
  apodo text not null check (char_length(apodo) between 2 and 40),
  colonia text not null check (char_length(colonia) between 2 and 60),
  puntos integer not null default 0 check (puntos between 0 and 100000),
  sellos integer not null default 0 check (sellos between 0 and 200),
  actualizado timestamptz not null default now()
);

alter table public.ojo_dueno enable row level security;
alter table public.ojo_presencia enable row level security;
alter table public.ojo_casos enable row level security;
alter table public.ojo_config enable row level security;
alter table public.ojo_liga enable row level security;
revoke all on public.ojo_dueno from anon, authenticated;
revoke all on public.ojo_presencia from anon, authenticated;
revoke all on public.ojo_casos from anon, authenticated;
revoke all on public.ojo_config from anon, authenticated;
revoke all on public.ojo_liga from anon, authenticated;

create or replace function public.ojo_pin_ok(p_pin text)
returns boolean language sql security definer stable
set search_path = public, extensions as $$
  select exists (
    select 1 from public.ojo_dueno
    where id = 1 and p_pin is not null and pin_hash = crypt(p_pin, pin_hash)
  );
$$;

create or replace function public.ojo_reclamar_dueno(p_pin text)
returns boolean language plpgsql security definer
set search_path = public, extensions as $$
declare v_insertadas integer;
begin
  if p_pin is null or p_pin !~ '^[0-9]{6,8}$' then return false; end if;
  insert into public.ojo_dueno (id, pin_hash)
  values (1, crypt(p_pin, gen_salt('bf')))
  on conflict (id) do nothing;
  get diagnostics v_insertadas = row_count;
  return v_insertadas = 1;
end;
$$;

create or replace function public.ojo_latido(
  p_dispositivo text, p_nombre text default null, p_metodo text default 'invitado')
returns void language plpgsql security definer
set search_path = public, extensions as $$
begin
  if p_dispositivo is null or char_length(p_dispositivo) not between 8 and 64 then return; end if;
  if p_metodo not in ('invitado','pin','whatsapp','google','facebook') then p_metodo := 'invitado'; end if;
  insert into public.ojo_presencia (dispositivo, nombre, metodo)
  values (p_dispositivo, nullif(left(coalesce(p_nombre,''),40),''), p_metodo)
  on conflict (dispositivo) do update
    set nombre = coalesce(excluded.nombre, public.ojo_presencia.nombre),
        metodo = excluded.metodo,
        ultima_visita = now(),
        visitas = public.ojo_presencia.visitas
          + case when public.ojo_presencia.ultima_visita < now() - interval '30 minutes' then 1 else 0 end;
end;
$$;

create or replace function public.ojo_publicar_caso(
  p_dispositivo text, p_fecha timestamptz, p_descripcion text,
  p_zona text default null, p_lat numeric default null, p_lon numeric default null,
  p_veredicto text default 'sin explicación todavía',
  p_hipotesis jsonb default null, p_huella text default null,
  p_apodo text default null, p_colonia text default null)
returns uuid language plpgsql security definer
set search_path = public, extensions as $$
declare v_id uuid; v_hoy integer;
begin
  if p_descripcion is null or char_length(trim(p_descripcion)) not between 3 and 600 then
    return null; end if;
  if p_veredicto not in ('explicado','probable','sin explicación todavía') then
    p_veredicto := 'sin explicación todavía'; end if;
  if p_fecha is null or p_fecha > now() + interval '1 day'
     or p_fecha < now() - interval '5 years' then return null; end if;
  if p_dispositivo is not null and char_length(p_dispositivo) between 8 and 64 then
    select count(*) into v_hoy from public.ojo_casos
      where dispositivo = p_dispositivo and creado_en::date = current_date;
    if v_hoy >= 20 then return null; end if;
  else
    p_dispositivo := null;
  end if;
  insert into public.ojo_casos
    (fecha, descripcion, zona, lat_aprox, lon_aprox, veredicto, hipotesis,
     huella, apodo, colonia, dispositivo)
  values
    (p_fecha, left(trim(p_descripcion),600), nullif(left(coalesce(p_zona,''),80),''),
     case when p_lat between -90 and 90 then round(p_lat,2) end,
     case when p_lon between -180 and 180 then round(p_lon,2) end,
     p_veredicto,
     case when pg_column_size(coalesce(p_hipotesis,'null'::jsonb)) <= 4096
          then p_hipotesis end,
     case when p_huella ~ '^[0-9a-f]{64}$' then p_huella end,
     nullif(left(coalesce(p_apodo,''),40),''),
     nullif(left(coalesce(p_colonia,''),60),''),
     p_dispositivo)
  returning id into v_id;
  return v_id;
end;
$$;

create or replace function public.ojo_casos_publicos(p_limite integer default 50)
returns jsonb language sql security definer stable
set search_path = public, extensions as $$
  select coalesce(jsonb_agg(fila order by fila.fecha desc), '[]'::jsonb)
  from (
    select id, fecha, descripcion, zona, lat_aprox, lon_aprox, veredicto,
           hipotesis, huella, apodo, colonia
    from public.ojo_casos
    where estado = 'visible'
    order by fecha desc
    limit least(greatest(coalesce(p_limite,50),1),100)
  ) fila;
$$;

create or replace function public.ojo_moderar_caso(
  p_pin text, p_id uuid, p_ocultar boolean default true)
returns boolean language plpgsql security definer
set search_path = public, extensions as $$
declare v_n integer;
begin
  if not public.ojo_pin_ok(p_pin) then return false; end if;
  update public.ojo_casos
    set estado = case when p_ocultar then 'oculto' else 'visible' end
    where id = p_id;
  get diagnostics v_n = row_count;
  return v_n = 1;
end;
$$;

create or replace function public.ojo_config_publica()
returns jsonb language sql security definer stable
set search_path = public, extensions as $$
  select jsonb_build_object('anuncio', anuncio, 'precios', precios,
                            'pago', pago, 'actualizado', actualizado)
  from public.ojo_config where id = 1;
$$;

create or replace function public.ojo_guardar_config(
  p_pin text, p_anuncio text, p_precios jsonb, p_pago text)
returns boolean language plpgsql security definer
set search_path = public, extensions as $$
begin
  if not public.ojo_pin_ok(p_pin) then return false; end if;
  update public.ojo_config set
    anuncio = left(coalesce(p_anuncio,''),300),
    precios = case when pg_column_size(coalesce(p_precios,'null'::jsonb)) <= 1024
                   then p_precios else precios end,
    pago = left(coalesce(nullif(trim(p_pago),''),'por confirmar'),200),
    actualizado = now()
  where id = 1;
  return true;
end;
$$;

create or replace function public.ojo_liga_registrar(
  p_dispositivo text, p_apodo text, p_colonia text,
  p_puntos integer default 0, p_sellos integer default 0)
returns boolean language plpgsql security definer
set search_path = public, extensions as $$
begin
  if p_dispositivo is null or char_length(p_dispositivo) not between 8 and 64 then
    return false; end if;
  if char_length(trim(coalesce(p_apodo,''))) not between 2 and 40 then return false; end if;
  if char_length(trim(coalesce(p_colonia,''))) not between 2 and 60 then return false; end if;
  insert into public.ojo_liga (dispositivo, apodo, colonia, puntos, sellos)
  values (p_dispositivo, left(trim(p_apodo),40), left(trim(p_colonia),60),
          least(greatest(coalesce(p_puntos,0),0),100000),
          least(greatest(coalesce(p_sellos,0),0),200))
  on conflict (dispositivo) do update
    set apodo = excluded.apodo, colonia = excluded.colonia,
        puntos = greatest(public.ojo_liga.puntos, excluded.puntos),
        sellos = greatest(public.ojo_liga.sellos, excluded.sellos),
        actualizado = now();
  return true;
end;
$$;

create or replace function public.ojo_liga_publica(p_limite integer default 50)
returns jsonb language sql security definer stable
set search_path = public, extensions as $$
  select coalesce(jsonb_agg(fila order by fila.puntos desc, fila.sellos desc),
                  '[]'::jsonb)
  from (
    select apodo, colonia, puntos, sellos, actualizado
    from public.ojo_liga
    order by puntos desc, sellos desc
    limit least(greatest(coalesce(p_limite,50),1),100)
  ) fila;
$$;

create or replace function public.ojo_estadisticas(p_pin text)
returns jsonb language plpgsql security definer
set search_path = public, extensions as $$
begin
  if not public.ojo_pin_ok(p_pin) then return null; end if;
  return jsonb_build_object(
    'usuarios', (select count(*) from public.ojo_presencia where metodo <> 'invitado'),
    'dispositivos', (select count(*) from public.ojo_presencia),
    'conectados', (select count(*) from public.ojo_presencia
                   where ultima_visita > now() - interval '5 minutes'),
    'visitas_hoy', (select count(*) from public.ojo_presencia
                    where ultima_visita::date = current_date),
    'visitas_total', (select coalesce(sum(visitas),0) from public.ojo_presencia),
    'casos_visibles', (select count(*) from public.ojo_casos where estado = 'visible'),
    'casos_ocultos', (select count(*) from public.ojo_casos where estado = 'oculto'),
    'en_liga', (select count(*) from public.ojo_liga)
  );
end;
$$;

revoke all on function public.ojo_pin_ok(text) from public;
revoke all on function public.ojo_reclamar_dueno(text) from public;
revoke all on function public.ojo_latido(text,text,text) from public;
revoke all on function public.ojo_publicar_caso(text,timestamptz,text,text,numeric,numeric,text,jsonb,text,text,text) from public;
revoke all on function public.ojo_casos_publicos(integer) from public;
revoke all on function public.ojo_moderar_caso(text,uuid,boolean) from public;
revoke all on function public.ojo_config_publica() from public;
revoke all on function public.ojo_guardar_config(text,text,jsonb,text) from public;
revoke all on function public.ojo_liga_registrar(text,text,text,integer,integer) from public;
revoke all on function public.ojo_liga_publica(integer) from public;
revoke all on function public.ojo_estadisticas(text) from public;
grant execute on function public.ojo_reclamar_dueno(text) to anon, authenticated;
grant execute on function public.ojo_latido(text,text,text) to anon, authenticated;
grant execute on function public.ojo_publicar_caso(text,timestamptz,text,text,numeric,numeric,text,jsonb,text,text,text) to anon, authenticated;
grant execute on function public.ojo_casos_publicos(integer) to anon, authenticated;
grant execute on function public.ojo_moderar_caso(text,uuid,boolean) to anon, authenticated;
grant execute on function public.ojo_config_publica() to anon, authenticated;
grant execute on function public.ojo_guardar_config(text,text,jsonb,text) to anon, authenticated;
grant execute on function public.ojo_liga_registrar(text,text,text,integer,integer) to anon, authenticated;
grant execute on function public.ojo_liga_publica(integer) to anon, authenticated;
grant execute on function public.ojo_estadisticas(text) to anon, authenticated;
