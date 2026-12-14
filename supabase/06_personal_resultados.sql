-- =============================================================
-- Parrilla de contenido · Aspaen Cali
-- 06 · Calendario personal (opcional, privado) y resultados de publicaciones
-- =============================================================

-- 1) Preferencias de cada usuario (calendario personal sí/no)
create table if not exists public.preferencias (
  user_id      uuid primary key references public.perfiles(id) on delete cascade default auth.uid(),
  cal_personal boolean not null default false,
  updated_at   timestamptz not null default now()
);
alter table public.preferencias enable row level security;
grant select, insert, update on public.preferencias to authenticated;
drop policy if exists pref_propias on public.preferencias;
create policy pref_propias on public.preferencias for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid() and public.mi_rol() is not null);

-- 2) Eventos personales: solo los ve y edita su dueño
create table if not exists public.personales (
  id         uuid primary key default gen_random_uuid(),
  owner      uuid not null references public.perfiles(id) on delete cascade default auth.uid(),
  fecha      date not null,
  hora       text not null default '09:00',
  titulo     text not null default 'Sin título',
  nota       text not null default '',
  created_at timestamptz not null default now()
);
create index if not exists personales_owner_fecha_idx on public.personales (owner, fecha);
alter table public.personales enable row level security;
grant select, insert, update, delete on public.personales to authenticated;
drop policy if exists personales_propios on public.personales;
create policy personales_propios on public.personales for all to authenticated
  using (owner = auth.uid()) with check (owner = auth.uid() and public.mi_rol() is not null);

-- 3) Resultados de cada publicación publicada (una fila por publicación)
--    metricas: {"Instagram":{"alcance":0,"vistas":0,"likes":0,"coment":0,"compart":0,"guard":0}, ...}
--    leads:    [{"n":1,"origen":"Mensaje directo","nota":"..."}]
create table if not exists public.resultados (
  pub_id         uuid primary key references public.publicaciones(id) on delete cascade,
  metricas       jsonb not null default '{}',
  leads          jsonb not null default '[]',
  medido         date,
  actualizado_por uuid references public.perfiles(id) on delete set null default auth.uid(),
  updated_at     timestamptz not null default now()
);
alter table public.resultados enable row level security;
grant select, insert, update on public.resultados to authenticated;
drop policy if exists res_ver on public.resultados;
create policy res_ver on public.resultados for select to authenticated
  using (public.mi_rol() is not null);
drop policy if exists res_crear on public.resultados;
create policy res_crear on public.resultados for insert to authenticated
  with check (public.mi_rol() is not null
    and exists (select 1 from public.publicaciones p where p.id = pub_id and p.estado = 'pub'));
drop policy if exists res_editar on public.resultados;
create policy res_editar on public.resultados for update to authenticated
  using (public.mi_rol() is not null)
  with check (public.mi_rol() is not null
    and exists (select 1 from public.publicaciones p where p.id = pub_id and p.estado = 'pub'));

-- 4) Tiempo real
do $$ begin
  begin alter publication supabase_realtime add table public.preferencias; exception when others then null; end;
  begin alter publication supabase_realtime add table public.personales;   exception when others then null; end;
  begin alter publication supabase_realtime add table public.resultados;   exception when others then null; end;
end $$;

-- 5) Funciones internas: no se pueden llamar sin iniciar sesión
revoke execute on function public.mi_rol() from public, anon;
grant execute on function public.mi_rol() to authenticated;
revoke execute on function public.validar_publicacion() from public, anon, authenticated;
