# Parrilla de contenido · Aspaen Cali

Calendario de contenido para las 4 sedes (Tayana y Entrevalles, preescolares; Juanambú y Tacurí, colegios). Incluye:

- Vistas de mes, semana y lista.
- Flujo de aprobación: Programado → En revisión → Aprobado → Publicado, con "En ajuste" cuando Dirección general solicita cambios.
- Banco de ideas.
- Calendario escolar.
- Resumen semanal.
- Historial de cada publicación.

**Tecnología:** una sola página (`index.html`) en Cloudflare Pages, con Supabase para los usuarios y la base de datos.

## Roles

| Rol | Puede |
| --- | --- |
| Dirección general (`direccion`) | Aprobar, solicitar ajustes, editar todo, eliminar |
| Comunicadora (`com`) | Crear, editar, enviar a revisión, marcar publicada, editar el calendario escolar |
| Community manager (`cm`) | Crear, editar, enviar a revisión, marcar publicada |
| Practicante (`prac`) | Crear, editar y enviar a revisión |
| Desarrollador (`dev`) | Todo lo anterior; no aparece en la lista de responsables |

Las reglas las hace cumplir la base de datos (`supabase/01_crear_parrilla.sql`), no solo la pantalla.

## Puesta en marcha

1. **Supabase:** crea un proyecto nuevo y ejecuta `supabase/01_crear_parrilla.sql` en el SQL Editor.
2. **Supabase → Authentication → Sign In / Providers:** desactiva "Allow new users to sign up". Solo el administrador crea usuarios.
3. **Supabase → Authentication → Users → Add user:** crea a cada persona con correo y contraseña y marca "Auto Confirm User".
4. Pon los correos, nombres y roles en `supabase/02_usuarios.sql` y ejecútalo.
5. Opcional: ejecuta `supabase/03_fechas_ejemplo.sql` para cargar un calendario escolar de ejemplo.
6. En `index.html`, reemplaza `SUPABASE_URL` y `SUPABASE_KEY` por los de **Project Settings → API**. Usa la clave **pública** (anon / publishable), nunca la secret / service_role.
7. **Cloudflare Pages:** conecta este repositorio. Sin comando de build; directorio de salida `/`.
8. **Supabase → Authentication → URL Configuration:** en "Site URL" pon la dirección de Cloudflare Pages. Así funciona el enlace de "¿Olvidaste tu contraseña?".

## Cuando cambia el equipo

En `supabase/02_usuarios.sql` hay un ejemplo para desactivar a alguien, por ejemplo al practicante del semestre anterior. Al nuevo lo creas en Authentication y lo agregas con el mismo archivo.
