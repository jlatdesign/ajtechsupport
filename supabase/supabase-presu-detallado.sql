-- =====================================================================
--  📋 Presupuesto «Detallado» (portal v9.17.0)
--  Las líneas (datos.lineas) guardan su costo (c) y su % de ganancia (mg),
--  y el presupuesto sus % propios (datos.det). Todo eso es privado: va en
--  presupuesto_priv. Esto asegura que, si un operador guarda, nunca quede
--  un costo ni un % en presupuestos (que el operador sí puede leer).
--  Requiere supabase-precios-priv.sql. Se puede correr varias veces.
-- =====================================================================
create or replace function public.presu_limpiar_datos(d jsonb)
returns jsonb language plpgsql immutable as $$
declare r jsonb := coalesce(d, '{}'::jsonb) - array['tarifa','salario','meta','det']; k text;
begin
  foreach k in array array['equipos','mat_extra','partidas'] loop
    if jsonb_typeof(r -> k) = 'array' then
      r := jsonb_set(r, array[k], (select coalesce(jsonb_agg(e - 'p'), '[]'::jsonb) from jsonb_array_elements(r -> k) e));
    end if;
  end loop;
  if jsonb_typeof(r -> 'lineas') = 'array' then
    r := jsonb_set(r, array['lineas'], (select coalesce(jsonb_agg(e - array['c','mg']), '[]'::jsonb) from jsonb_array_elements(r -> 'lineas') e));
  end if;
  return r;
end $$;
revoke all on function public.presu_limpiar_datos(jsonb) from public, anon, authenticated;
