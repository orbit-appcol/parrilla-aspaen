-- =============================================================
-- Parrilla de contenido · Aspaen Cali
-- 02 · Dar acceso al equipo
--
-- 1. Crea cada persona en Supabase → Authentication → Users → Add user
--    → Create new user: correo + contraseña, marca "Auto Confirm User".
-- 2. Cambia los correos y nombres de abajo y ejecuta este archivo.
--
-- Roles:
--   direccion → Dirección general: aprueba o solicita ajustes, edita todo
--   com       → Comunicación: crea, edita, marca publicado, calendario escolar
--   cm        → Community manager: crea, edita, marca publicado
--   prac      → Practicante: crea y edita, no marca publicado
--   dev       → Desarrollador: acceso total (no aparece como responsable)
-- =============================================================

insert into public.perfiles (id, nombre, rol)
select id, v.nombre, v.rol
from (values
  ('direccion@correo.com',   'Nombre de Dirección general', 'direccion'),
  ('comunicadora@correo.com','Nombre de la comunicadora',   'com'),
  ('cm@correo.com',          'Nombre del CM',               'cm'),
  ('practicante@correo.com', 'Nombre del practicante',      'prac')
) as v(email, nombre, rol)
join auth.users u on lower(u.email) = lower(v.email)
on conflict (id) do update set nombre = excluded.nombre, rol = excluded.rol, activo = true;

-- Revisa que estén los cuatro:
select p.nombre, p.rol, u.email, p.activo
from public.perfiles p join auth.users u on u.id = p.id
order by p.rol;

-- Cuando alguien salga del equipo (por ejemplo, el practicante del semestre):
-- update public.perfiles set activo = false
--   where id = (select id from auth.users where email = 'practicante@correo.com');
