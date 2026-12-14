-- Todo el equipo puede aprobar, solicitar ajustes o no aprobar piezas en revisión.
-- Dirección general recibe un aviso en la parrilla por las decisiones que toman otras personas.
create or replace function public.validar_publicacion()
returns trigger language plpgsql security definer set search_path to 'public' as $function$
declare
  r              text    := public.mi_rol();
  admin          boolean := r in ('direccion','dev');
  puede_publicar boolean := r in ('com','cm','dev') or old.resp = auth.uid();
  solo_link      boolean := (to_jsonb(new) - array['link_pub','publicado_at','updated_at'])
                          = (to_jsonb(old) - array['link_pub','publicado_at','updated_at']);
begin
  if r is null then
    raise exception 'No tienes acceso a la parrilla';
  end if;

  if old.estado = 'pub' and not admin and not (puede_publicar and solo_link) then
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
    -- Cualquier persona del equipo decide sobre una pieza en revisión.
    -- Devolver una aprobada o reabrir una no aprobada sigue siendo de Dirección general.
    if new.estado in ('apr','aju','noap') and old.estado <> 'rev' and not admin then
      raise exception 'Solo Dirección general puede devolver o reabrir una publicación';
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
    if new.estado = 'pub' then
      new.publicado_at := now();
    elsif old.estado = 'pub' then
      new.publicado_at := null;
    end if;
  end if;

  new.creado_por := old.creado_por;
  new.created_at := old.created_at;
  new.updated_at := now();
  return new;
end $function$;

revoke execute on function public.validar_publicacion() from public, anon, authenticated;
