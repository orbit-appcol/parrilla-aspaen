-- Idea de contenido (objetivo, estructura, material y referencias) y fecha real de publicación
alter table public.publicaciones add column if not exists idea jsonb not null default '{}'::jsonb;
alter table public.publicaciones add column if not exists publicado_at timestamptz;

-- Fecha real de publicación para las que ya estaban publicadas (desde el historial)
alter table public.publicaciones disable trigger user;
update public.publicaciones p set publicado_at = h.created_at
from (select pub_id, max(created_at) created_at from public.historial where texto like 'Marcó como publicada%' group by pub_id) h
where h.pub_id = p.id and p.estado = 'pub' and p.publicado_at is null;
alter table public.publicaciones enable trigger user;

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
