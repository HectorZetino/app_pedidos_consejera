create table clientes (
  id uuid primary key default gen_random_uuid(),
  usuario_id uuid not null default auth.uid() references auth.users(id),
  nombre text not null check (length(trim(nombre)) > 0),
  telefono text,
  notas text,
  activo boolean not null default true,
  creado_en timestamptz not null default now()
);

create table marcas (
  id uuid primary key default gen_random_uuid(),
  usuario_id uuid not null default auth.uid() references auth.users(id),
  nombre text not null check (length(trim(nombre)) > 0),
  activo boolean not null default true,
  unique (usuario_id, nombre)
);

create table pedidos (
  id uuid primary key default gen_random_uuid(),
  usuario_id uuid not null default auth.uid() references auth.users(id),
  cliente_id uuid not null references clientes(id),
  fecha_pedido date not null,
  notas text,
  anulado boolean not null default false,
  creado_en timestamptz not null default now()
);

create table pedido_detalle (
  id uuid primary key default gen_random_uuid(),
  usuario_id uuid not null default auth.uid() references auth.users(id),
  pedido_id uuid not null references pedidos(id),
  marca_id uuid not null references marcas(id),
  producto text not null check (length(trim(producto)) > 0),
  cantidad integer not null default 1 check (cantidad > 0),
  precio numeric(10,2) not null check (precio >= 0),
  fecha_llegada date,
  fecha_entrega date,
  cancelado boolean not null default false
);

create table abonos (
  id uuid primary key default gen_random_uuid(),
  usuario_id uuid not null default auth.uid() references auth.users(id),
  cliente_id uuid not null references clientes(id),
  fecha date not null,
  monto numeric(10,2) not null check (monto > 0),
  notas text,
  anulado boolean not null default false,
  creado_en timestamptz not null default now()
);

create index on pedidos (cliente_id, fecha_pedido);
create index on pedido_detalle (pedido_id);
create index on abonos (cliente_id, fecha);

-- Seguridad: cada usuario ve y toca solo lo suyo
alter table clientes enable row level security;
alter table marcas enable row level security;
alter table pedidos enable row level security;
alter table pedido_detalle enable row level security;
alter table abonos enable row level security;

create policy propio on clientes for all to authenticated
  using (usuario_id = auth.uid()) with check (usuario_id = auth.uid());
create policy propio on marcas for all to authenticated
  using (usuario_id = auth.uid()) with check (usuario_id = auth.uid());
create policy propio on pedidos for all to authenticated
  using (usuario_id = auth.uid()) with check (usuario_id = auth.uid());
create policy propio on pedido_detalle for all to authenticated
  using (usuario_id = auth.uid()) with check (usuario_id = auth.uid());
create policy propio on abonos for all to authenticated
  using (usuario_id = auth.uid()) with check (usuario_id = auth.uid());

-- Pedidos con lo pagado, aplicando abonos del más antiguo al más nuevo
create view v_pedidos with (security_invoker = true) as
with totales as (
  select p.id, p.cliente_id, p.fecha_pedido, p.creado_en, p.notas,
    coalesce(sum(d.cantidad * d.precio) filter (where not d.cancelado), 0) as total,
    count(d.id) filter (where not d.cancelado) as productos,
    count(d.id) filter (where not d.cancelado and d.fecha_entrega is null
                        and d.fecha_llegada is null) as por_llegar,
    count(d.id) filter (where not d.cancelado and d.fecha_entrega is null
                        and d.fecha_llegada is not null) as por_entregar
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
       then greatest(fecha_pedido, fecha_cubierto) end as fecha_pagado
from calculo;

-- Saldo por clienta: positivo = debe, negativo = saldo a favor
create view v_saldos with (security_invoker = true) as
select c.id as cliente_id, c.nombre, c.telefono,
  coalesce(d.pedido, 0) as total_pedido,
  coalesce(a.abonado, 0) as total_abonado,
  coalesce(d.pedido, 0) - coalesce(a.abonado, 0) as saldo,
  greatest(0, coalesce(d.entregado, 0) - coalesce(a.abonado, 0)) as debe_entregado,
  a.ultimo_abono
from clientes c
left join (
  select p.cliente_id,
    sum(x.cantidad * x.precio) as pedido,
    sum(x.cantidad * x.precio) filter (where x.fecha_entrega is not null) as entregado
  from pedidos p join pedido_detalle x on x.pedido_id = p.id
  where not p.anulado and not x.cancelado
  group by p.cliente_id
) d on d.cliente_id = c.id
left join (
  select cliente_id, sum(monto) as abonado, max(fecha) as ultimo_abono
  from abonos where not anulado group by cliente_id
) a on a.cliente_id = c.id;

-- Guarda el pedido y sus productos juntos: o entra todo, o no entra nada
create function crear_pedido(
  p_cliente_id uuid, p_fecha date, p_notas text, p_productos jsonb
) returns uuid language plpgsql security invoker as $$
declare v_id uuid;
begin
  if p_productos is null or jsonb_array_length(p_productos) = 0 then
    raise exception 'El pedido necesita al menos un producto';
  end if;
  insert into pedidos (cliente_id, fecha_pedido, notas)
  values (p_cliente_id, p_fecha, p_notas) returning id into v_id;
  insert into pedido_detalle (pedido_id, marca_id, producto, cantidad, precio)
  select v_id, x.marca_id, x.producto, x.cantidad, x.precio
  from jsonb_to_recordset(p_productos)
    as x(marca_id uuid, producto text, cantidad integer, precio numeric);
  return v_id;
end $$;
