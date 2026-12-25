-- 0002: permisos explícitos y ajustes sobre 0001_inicial.sql
-- Ejecutar una sola vez, después de 0001.

-- 1. Permisos -----------------------------------------------------------------
-- Desde 2026 Supabase ya no abre solas las tablas nuevas a la app: hay que dar
-- el permiso a mano. RLS (0001) sigue decidiendo qué filas ve cada usuario.
-- No se da permiso de borrar: pedidos y abonos se anulan, no se borran.

-- Conserva el orden en que se escribieron los productos de un pedido
alter table pedido_detalle
  add column orden bigint generated always as identity;

revoke all on clientes, marcas, pedidos, pedido_detalle, abonos,
  v_pedidos, v_saldos from anon, authenticated;

grant select, insert, update
  on clientes, marcas, pedidos, pedido_detalle, abonos to authenticated;
grant select on v_pedidos, v_saldos to authenticated;

-- 2. Resumen para la pantalla Inicio --------------------------------------------
-- "total_deben" suma solo a quienes deben; un saldo a favor no lo rebaja.
create view v_resumen with (security_invoker = true) as
select
  (select coalesce(sum(saldo), 0) from v_saldos where saldo > 0) as total_deben,
  (select count(*) from v_saldos where saldo > 0) as clientas_deben,
  (select coalesce(sum(por_entregar), 0) from v_pedidos) as por_entregar,
  (select coalesce(sum(por_llegar), 0) from v_pedidos) as por_llegar;

-- 3. Productos usados antes, con su último precio --------------------------------
create view v_productos_usados with (security_invoker = true) as
select distinct on (d.marca_id, lower(trim(d.producto)))
  d.marca_id, trim(d.producto) as producto, d.precio, p.fecha_pedido as ultima_fecha
from pedido_detalle d
join pedidos p on p.id = d.pedido_id
where not p.anulado
order by d.marca_id, lower(trim(d.producto)),
  p.fecha_pedido desc, p.creado_en desc, d.orden desc;

revoke all on v_resumen, v_productos_usados from anon, authenticated;
grant select on v_resumen, v_productos_usados to authenticated;

-- 4. crear_pedido seguro ante reintentos -----------------------------------------
-- La app manda el id del pedido. Si la señal se corta después de guardar y ella
-- toca "Guardar" otra vez, no se crea un pedido repetido.
drop function crear_pedido(uuid, date, text, jsonb);

create function crear_pedido(
  p_id uuid, p_cliente_id uuid, p_fecha date, p_notas text, p_productos jsonb
) returns uuid language plpgsql security invoker set search_path = public as $$
begin
  if p_productos is null or jsonb_array_length(p_productos) = 0 then
    raise exception 'El pedido necesita al menos un producto';
  end if;

  insert into pedidos (id, cliente_id, fecha_pedido, notas)
  values (p_id, p_cliente_id, p_fecha, p_notas)
  on conflict (id) do nothing;

  if not found then
    -- Ya se había guardado en un intento anterior
    return p_id;
  end if;

  insert into pedido_detalle (pedido_id, marca_id, producto, cantidad, precio)
  select p_id, x.marca_id, trim(x.producto), x.cantidad, x.precio
  from jsonb_to_recordset(p_productos)
    as x(marca_id uuid, producto text, cantidad integer, precio numeric);

  return p_id;
end $$;

revoke all on function crear_pedido(uuid, uuid, date, text, jsonb) from public, anon;
grant execute on function crear_pedido(uuid, uuid, date, text, jsonb) to authenticated;
