-- =====================================================================
--  📁 Archivos (portal v9.18.0)
--  Carpeta de archivos privada en Tools: el admin y los operadores ven,
--  suben y descargan; solo el admin borra o reemplaza.
--  Requiere es_staff() y es_admin(). Se puede correr varias veces.
-- =====================================================================

-- 1) Bucket privado (50 MB por archivo, el máximo del plan gratis)
insert into storage.buckets (id, name, public, file_size_limit)
values ('archivos', 'archivos', false, 52428800)
on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit;

-- 2) Permisos
drop policy if exists archivos_ver on storage.objects;
drop policy if exists archivos_subir on storage.objects;
drop policy if exists archivos_cambia on storage.objects;
drop policy if exists archivos_borrar on storage.objects;
create policy archivos_ver on storage.objects for select to authenticated using (bucket_id = 'archivos' and public.es_staff());
create policy archivos_subir on storage.objects for insert to authenticated with check (bucket_id = 'archivos' and public.es_staff());
create policy archivos_cambia on storage.objects for update to authenticated using (bucket_id = 'archivos' and public.es_admin()) with check (bucket_id = 'archivos' and public.es_admin());
create policy archivos_borrar on storage.objects for delete to authenticated using (bucket_id = 'archivos' and public.es_admin());

-- 3) Registro de actividad: subir, descargar y borrar archivos
create or replace function public.registrar_actividad(p_evento text, p_cliente text default null, p_objeto_id uuid default null, p_objeto text default null, p_tipo text default null, p_detalle jsonb default null)
returns void language plpgsql security definer set search_path to 'public' as $function$
declare sev smallint; cat text;
begin
  if auth.uid() is null then raise exception 'no autorizado'; end if;
  select s, c into sev, cat from (values
    ('signed_in',          1::smallint, 'access'),
    ('account_pw_changed', 3::smallint, 'access'),
    ('password_viewed',    2::smallint, 'security'),
    ('password_copied',    2::smallint, 'security'),
    ('pw_history_viewed',  2::smallint, 'security'),
    ('export_backup',      3::smallint, 'data'),
    ('export_csv',         case when coalesce((p_detalle ->> 'pw')::boolean, false) then 3 else 2 end::smallint, 'data'),
    ('import_excel',       1::smallint, 'data'),
    ('file_uploaded',      1::smallint, 'data'),
    ('file_downloaded',    1::smallint, 'data'),
    ('file_deleted',       3::smallint, 'data')
  ) v(e, s, c) where e = p_evento;
  if sev is null then raise exception 'evento no permitido: %', p_evento; end if;
  insert into actividad (usuario, user_id, categoria, evento, severidad, cliente, objeto_id, objeto, tipo, cambios)
  values (act_usuario(), auth.uid(), cat, p_evento, sev, p_cliente, p_objeto_id, left(p_objeto, 200), p_tipo, p_detalle);
end $function$;
