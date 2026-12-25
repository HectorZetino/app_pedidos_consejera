-- 0003: fechas previstas de llegada y entrega
-- Ejecutar una sola vez, después de 0002.
-- Una fecha prevista no cuenta como llegado ni entregado: eso se marca aparte.

alter table pedido_detalle
  add column llegada_prevista date,
  add column entrega_prevista date;

-- La misma vista de 0001, con la fecha prevista más cercana al final
create or replace view v_pedidos with (security_invoker = true) as
with totales as (
  select p.id, p.cliente_id, p.fecha_pedido, p.creado_en, p.notas,
    coalesce(sum(d.cantidad * d.precio) filter (where not d.cancelado), 0) as total,
    count(d.id) filter (where not d.cancelado) as productos,
    count(d.id) filter (where not d.cancelado and d.fecha_entrega is null
                        and d.fecha_llegada is null) as por_llegar,
    count(d.id) filter (where not d.cancelado and d.fecha_entrega is null
                        and d.fecha_llegada is not null) as por_entregar,
    min(d.llegada_prevista) filter (where not d.cancelado and d.fecha_entrega is null
                        and d.fecha_llegada is null) as llegada_prevista,
    min(d.entrega_prevista) filter (where not d.cancelado
                        and d.fecha_entrega is null) as entrega_prevista
  from pedidos p
  left join pedido_detalle d on d.pedido_id = p.id
  where not p.anulado
  group by p.id
),
acumulado as (
  select t.*, sum(total) over (
    partition by cliente_id order by fecha_pedido, creado_en, id) as acum
  from totales t
),
abonos_acum as (
  select cliente_id, fecha, sum(monto) over (
    partition by cliente_id order by fecha, creado_en, id) as acum
  from abonos where not anulado
),
calculo as (
  select a.*,
    greatest(0, least(a.total,
      coalesce((select max(b.acum) from abonos_acum b
                where b.cliente_id = a.cliente_id), 0) - (a.acum - a.total))) as pagado,
    (select min(b.fecha) from abonos_acum b
     where b.cliente_id = a.cliente_id and b.acum >= a.acum) as fecha_cubierto
  from acumulado a
)
select id, cliente_id, fecha_pedido, notas, productos, por_llegar, por_entregar,
  total, pagado, total - pagado as pendiente,
  case when total > 0 and pagado = total
       then greatest(fecha_pedido, fecha_cubierto) end as fecha_pagado,
  llegada_prevista, entrega_prevista
from calculo;

-- crear_pedido también recibe las fechas de cada producto
create or replace function crear_pedido(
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

  insert into pedido_detalle (pedido_id, marca_id, producto, cantidad, precio,
    fecha_llegada, fecha_entrega, llegada_prevista, entrega_prevista)
  select p_id, x.marca_id, trim(x.producto), x.cantidad, x.precio,
    x.fecha_llegada, x.fecha_entrega, x.llegada_prevista, x.entrega_prevista
  from jsonb_to_recordset(p_productos)
    as x(marca_id uuid, producto text, cantidad integer, precio numeric,
         fecha_llegada date, fecha_entrega date,
         llegada_prevista date, entrega_prevista date);

  return p_id;
end $$;
