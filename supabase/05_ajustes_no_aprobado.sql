-- =============================================================
-- Parrilla de contenido · Aspaen Cali
-- 05 · "No aprobado", listas editables (Ajustes), Instagram y Facebook
--      por separado y el responsable puede marcar como publicada.
-- Ejecutar UNA vez en Supabase → SQL Editor → Run.
-- =============================================================

-- 1) Estado "No aprobado" (noap) y categorías libres
alter table public.publicaciones drop constraint if exists publicaciones_estado_check;
alter table public.publicaciones add constraint publicaciones_estado_check
  check (estado in ('prog','rev','aju','apr','pub','noap'));
alter table public.publicaciones drop constraint if exists publicaciones_nivel_check;

-- 2) Redes por nombre: "Instagram + Facebook" pasa a ser dos redes separadas
--    (la regla del flujo se pausa solo durante esta conversión)
alter table public.publicaciones disable trigger validar_publicacion;
update public.publicaciones p set redes = coalesce((
  select array_agg(distinct x order by x)
  from unnest(p.redes) as r,
       unnest(case r when 'igfb' then array['Instagram','Facebook']
                     when 'app'  then array['App Aspaen']
                     else array[r] end) as x), '{Instagram,Facebook}');
alter table public.publicaciones enable trigger validar_publicacion;
alter table public.publicaciones alter column redes set default '{Instagram,Facebook}';

-- 3) Listas editables desde la herramienta (menú → Ajustes)
create table if not exists public.ajustes (
  clave      text primary key check (clave in ('pilares','categorias','formatos','redes')),
  valores    jsonb not null default '[]',
  updated_at timestamptz not null default now()
);
insert into public.ajustes (clave, valores) values
  ('pilares',    '["Vida escolar","Académico","Formación en virtudes","Eventos","Admisiones","Familias","Fechas especiales","Institucional"]'),
  ('categorias', '["Estratégica","Táctica","Operativa"]'),
  ('formatos',   '["Post","Carrusel","Reel","Historia","Video","Noticia"]'),
  ('redes',      '["Instagram","Facebook","App Aspaen"]')
on conflict (clave) do nothing;

alter table public.ajustes enable row level security;
grant select, insert, update on public.ajustes to authenticated;
drop policy if exists ajustes_ver on public.ajustes;
create policy ajustes_ver on public.ajustes for select to authenticated
  using (public.mi_rol() is not null);
drop policy if exists ajustes_crear on public.ajustes;
create policy ajustes_crear on public.ajustes for insert to authenticated
  with check (public.mi_rol() in ('direccion','com','dev'));
drop policy if exists ajustes_editar on public.ajustes;
create policy ajustes_editar on public.ajustes for update to authenticated
  using (public.mi_rol() in ('direccion','com','dev'))
  with check (public.mi_rol() in ('direccion','com','dev'));

do $$ begin
  begin alter publication supabase_realtime add table public.ajustes; exception when others then null; end;
end $$;

-- 4) Reglas del flujo (incluye "No aprobado" y el responsable que publica)
create or replace function public.validar_publicacion() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  r              text    := public.mi_rol();
  admin          boolean := r in ('direccion','dev');          -- Dirección general y Desarrollador
  puede_publicar boolean := r in ('com','cm','dev') or old.resp = auth.uid();
begin
  if r is null then
    raise exception 'No tienes acceso a la parrilla';
  end if;

  if old.estado = 'pub' and not admin then
    raise exception 'Solo Dirección general puede modificar una publicación ya publicada';
  end if;
  if old.estado = 'noap' and not admin then
    raise exception 'Solo Dirección general puede reabrir una publicación no aprobada';
  end if;
  if old.estado = 'apr' and not admin
     and not (new.estado = 'pub' and puede_publicar) then
    raise exception 'Solo Dirección general puede modificar una publicación aprobada';
  end if;

  if new.estado <> old.estado then
    if new.estado in ('apr','aju','noap') and not admin then
      raise exception 'Solo Dirección general aprueba, solicita ajustes o marca como no aprobada';
    end if;
    if new.estado = 'apr' and old.estado <> 'rev' then
      raise exception 'Solo se aprueban publicaciones en revisión';
    end if;
    if new.estado = 'pub' and (not puede_publicar or old.estado <> 'apr') then
      raise exception 'Solo el responsable, la comunicadora o el CM marcan como publicada una publicación aprobada';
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

-- Revisión
select clave, valores from public.ajustes order by clave;
