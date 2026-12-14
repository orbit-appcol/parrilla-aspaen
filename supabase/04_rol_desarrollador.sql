-- =============================================================
-- Parrilla de contenido · Aspaen Cali
-- 04 · Rol Desarrollador (acceso total, oculto en "Responsable")
-- Ejecutar UNA vez en Supabase → SQL Editor, si ya corriste el 01.
-- =============================================================

alter table public.perfiles drop constraint if exists perfiles_rol_check;
alter table public.perfiles add constraint perfiles_rol_check
  check (rol in ('direccion','com','cm','prac','dev'));

drop policy if exists pub_borrar on public.publicaciones;
create policy pub_borrar on public.publicaciones for delete to authenticated
  using (public.mi_rol() in ('direccion','dev') or (creado_por = auth.uid() and estado <> 'pub'));

drop policy if exists fechas_crear on public.fechas_escolares;
create policy fechas_crear on public.fechas_escolares for insert to authenticated
  with check (public.mi_rol() in ('direccion','com','dev'));
drop policy if exists fechas_borrar on public.fechas_escolares;
create policy fechas_borrar on public.fechas_escolares for delete to authenticated
  using (public.mi_rol() in ('direccion','com','dev'));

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

-- -------------------------------------------------------------
-- Tu usuario de desarrollador
-- 1. Créalo en Authentication → Users → Add user (correo + contraseña, Auto Confirm User).
-- 2. Cambia el correo y el nombre, y ejecuta:
-- -------------------------------------------------------------
insert into public.perfiles (id, nombre, rol)
select id, 'Juan Camilo Giraldo', 'dev' from auth.users
where lower(email) = lower('TU_CORREO@ejemplo.com')
on conflict (id) do update set rol = 'dev', activo = true;

select p.nombre, p.rol, u.email from public.perfiles p join auth.users u on u.id = p.id order by p.rol;
