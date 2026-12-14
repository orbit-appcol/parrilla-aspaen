-- =============================================================
-- Parrilla de contenido · Aspaen Cali
-- 01 · Crear tablas, permisos y reglas
-- Ejecutar UNA vez en Supabase → SQL Editor → New query → Run
-- =============================================================

create extension if not exists pgcrypto;

-- Personas del equipo (una fila por usuario de Authentication)
create table if not exists public.perfiles (
  id         uuid primary key references auth.users on delete cascade,
  nombre     text not null,
  rol        text not null check (rol in ('direccion','com','cm','prac','dev')),
  activo     boolean not null default true,
  created_at timestamptz not null default now()
);

-- Publicaciones de la parrilla (fecha vacía = banco de ideas)
create table if not exists public.publicaciones (
  id         uuid primary key default gen_random_uuid(),
  fecha      date,
  hora       text not null default '12:00',
  sede       text not null check (sede in ('tay','ent','jua','tac','gen')),
  redes      text[] not null default '{igfb}',
  formato    text not null default 'Post',
  pilar      text not null default 'Vida escolar',
  nivel      text not null default 'Operativa' check (nivel in ('Estratégica','Táctica','Operativa')),
  titulo     text not null default 'Sin título',
  estado     text not null default 'prog' check (estado in ('prog','rev','aju','apr','pub')),
  resp       uuid references public.perfiles(id) on delete set null,
  caption    text not null default '',
  hashtags   text not null default '',
  pieza      text not null default '',
  link_pub   text not null default '',
  creado_por uuid references public.perfiles(id) on delete set null default auth.uid(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists publicaciones_fecha_idx on public.publicaciones (fecha);

-- Historial y comentarios de cada publicación
create table if not exists public.historial (
  id         uuid primary key default gen_random_uuid(),
  pub_id     uuid not null references public.publicaciones on delete cascade,
  autor      uuid references public.perfiles(id) on delete set null default auth.uid(),
  texto      text not null,
  ajuste     boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists historial_pub_idx on public.historial (pub_id);

-- Calendario escolar
create table if not exists public.fechas_escolares (
  id         uuid primary key default gen_random_uuid(),
  fecha      date not null,
  nombre     text not null,
  sede       text not null default 'gen' check (sede in ('tay','ent','jua','tac','gen')),
  created_at timestamptz not null default now()
);

-- Rol de quien está conectado (null si no es del equipo o está inactivo)
create or replace function public.mi_rol() returns text
language sql stable security definer set search_path = public as $$
  select rol from public.perfiles where id = auth.uid() and activo
$$;

-- -------------------- Permisos de tabla --------------------
-- Los proyectos nuevos de Supabase no abren las tablas creadas por SQL.
-- Solo usuarios con sesión; las reglas por filas de abajo limitan qué puede hacer cada rol.
grant usage on schema public to authenticated;
grant select                         on public.perfiles         to authenticated;
grant select, insert, update, delete on public.publicaciones    to authenticated;
grant select, insert                 on public.historial        to authenticated;
grant select, insert, delete         on public.fechas_escolares to authenticated;
grant execute on function public.mi_rol() to authenticated;

-- -------------------- Seguridad por filas --------------------
alter table public.perfiles         enable row level security;
alter table public.publicaciones    enable row level security;
alter table public.historial        enable row level security;
alter table public.fechas_escolares enable row level security;

-- Perfiles: el equipo los ve; solo se crean o cambian desde el SQL Editor
drop policy if exists perfiles_ver on public.perfiles;
create policy perfiles_ver on public.perfiles for select to authenticated
  using (public.mi_rol() is not null);

-- Publicaciones
drop policy if exists pub_ver on public.publicaciones;
create policy pub_ver on public.publicaciones for select to authenticated
  using (public.mi_rol() is not null);

drop policy if exists pub_crear on public.publicaciones;
create policy pub_crear on public.publicaciones for insert to authenticated
  with check (public.mi_rol() is not null and creado_por = auth.uid() and estado = 'prog');

drop policy if exists pub_editar on public.publicaciones;
create policy pub_editar on public.publicaciones for update to authenticated
  using (public.mi_rol() is not null) with check (public.mi_rol() is not null);

drop policy if exists pub_borrar on public.publicaciones;
create policy pub_borrar on public.publicaciones for delete to authenticated
  using (public.mi_rol() in ('direccion','dev') or (creado_por = auth.uid() and estado <> 'pub'));

-- Historial: todos leen y escriben a su nombre; nadie lo borra ni lo cambia
drop policy if exists hist_ver on public.historial;
create policy hist_ver on public.historial for select to authenticated
  using (public.mi_rol() is not null);
drop policy if exists hist_crear on public.historial;
create policy hist_crear on public.historial for insert to authenticated
  with check (public.mi_rol() is not null and autor = auth.uid());

-- Calendario escolar: todos lo ven; Dirección general y comunicadora lo editan
drop policy if exists fechas_ver on public.fechas_escolares;
create policy fechas_ver on public.fechas_escolares for select to authenticated
  using (public.mi_rol() is not null);
drop policy if exists fechas_crear on public.fechas_escolares;
create policy fechas_crear on public.fechas_escolares for insert to authenticated
  with check (public.mi_rol() in ('direccion','com','dev'));
drop policy if exists fechas_borrar on public.fechas_escolares;
create policy fechas_borrar on public.fechas_escolares for delete to authenticated
  using (public.mi_rol() in ('direccion','com','dev'));

-- -------------------- Reglas del flujo de aprobación --------------------
create or replace function public.validar_publicacion() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  r     text := public.mi_rol();
  admin boolean := r in ('direccion','dev');   -- Dirección general y Desarrollador
begin
  if r is null then
    raise exception 'No tienes acceso a la parrilla';
  end if;

  -- Publicadas y aprobadas: solo Dirección general (o Desarrollador) las modifica,
  -- salvo marcar como publicada (comunicadora o CM)
  if old.estado = 'pub' and not admin then
    raise exception 'Solo Dirección general puede modificar una publicación ya publicada';
  end if;
  if old.estado = 'apr' and not admin
     and not (new.estado = 'pub' and r in ('com','cm')) then
    raise exception 'Solo Dirección general puede modificar una publicación aprobada';
  end if;

  if new.estado <> old.estado then
    if new.estado in ('apr','aju') and not admin then
      raise exception 'Solo Dirección general aprueba o solicita ajustes';
    end if;
    if new.estado = 'apr' and old.estado <> 'rev' then
      raise exception 'Solo se aprueban publicaciones en revisión';
    end if;
    if new.estado = 'pub' and (r not in ('com','cm','dev') or old.estado <> 'apr') then
      raise exception 'Solo la comunicadora o el CM marcan como publicada una publicación aprobada';
    end if;
    if new.estado = 'rev' and old.estado not in ('prog','aju') then
      raise exception 'Esta publicación no se puede enviar a revisión';
    end if;
    if new.estado = 'prog' and not admin then
      raise exception 'Solo Dirección general puede devolver una publicación a programado';
    end if;
  end if;

  new.creado_por := old.creado_por;
  new.created_at := old.created_at;
  new.updated_at := now();
  return new;
end $$;

drop trigger if exists validar_publicacion on public.publicaciones;
create trigger validar_publicacion before update on public.publicaciones
  for each row execute function public.validar_publicacion();

-- -------------------- Tiempo real --------------------
do $$ begin
  begin alter publication supabase_realtime add table public.publicaciones; exception when others then null; end;
  begin alter publication supabase_realtime add table public.historial; exception when others then null; end;
  begin alter publication supabase_realtime add table public.fechas_escolares; exception when others then null; end;
end $$;
