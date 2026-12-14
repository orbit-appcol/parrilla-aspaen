-- Permite editar fechas del calendario escolar (Dirección, comunicadora y desarrollador)
grant update on public.fechas_escolares to authenticated;
drop policy if exists fechas_editar on public.fechas_escolares;
create policy fechas_editar on public.fechas_escolares for update to authenticated
  using (public.mi_rol() in ('direccion','com','dev'))
  with check (public.mi_rol() in ('direccion','com','dev'));
