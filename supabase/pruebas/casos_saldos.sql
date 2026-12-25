-- Los seis casos de la sección 7 de PLANO.md, más seguridad y reintentos.
-- Corre en el Postgres local de 00_supabase_simulado.sql. Todo se deshace al final.
\set ON_ERROR_STOP on
begin;
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated"}', true);

create function pg_temp.igual(caso text, obtenido anyelement, esperado anyelement)
returns void language plpgsql as $$
begin
  if obtenido is distinct from esperado then
    raise exception 'FALLA %: se obtuvo % y se esperaba %', caso, obtenido, esperado;
  end if;
  raise notice 'OK  %', caso;
end $$;

create function pg_temp.pedido(cliente uuid, fecha date, precios numeric[])
returns uuid language sql as $$
  select crear_pedido(gen_random_uuid(), cliente, fecha, null,
    (select jsonb_agg(jsonb_build_object('marca_id', (select id from marcas limit 1),
       'producto', 'Producto ' || n, 'cantidad', 1, 'precio', p) order by n)
     from unnest(precios) with ordinality t(p, n)))
$$;

insert into marcas (nombre) values ('Marca de prueba');
insert into clientes (id, nombre) values
  ('10000000-0000-0000-0000-000000000001', 'Caso 1'),
  ('10000000-0000-0000-0000-000000000002', 'Casos 2 y 3'),
  ('10000000-0000-0000-0000-000000000004', 'Caso 4'),
  ('10000000-0000-0000-0000-000000000005', 'Caso 5'),
  ('10000000-0000-0000-0000-000000000006', 'Caso 6');

do $$
declare
  c1 uuid := '10000000-0000-0000-0000-000000000001';
  c2 uuid := '10000000-0000-0000-0000-000000000002';
  c4 uuid := '10000000-0000-0000-0000-000000000004';
  c5 uuid := '10000000-0000-0000-0000-000000000005';
  c6 uuid := '10000000-0000-0000-0000-000000000006';
  a uuid; b uuid; x uuid; v numeric; f date; n bigint;
begin
  -- Caso 1
  a := pg_temp.pedido(c1, '2026-01-01', '{200}');
  b := pg_temp.pedido(c1, '2026-01-05', '{100}');
  insert into abonos (cliente_id, fecha, monto) values (c1, '2026-01-10', 250);
  select pagado, fecha_pagado into v, f from v_pedidos where id = a;
  perform pg_temp.igual('1: A pagado', v, 200::numeric);
  perform pg_temp.igual('1: fecha de pago de A', f, '2026-01-10'::date);
  select pagado into v from v_pedidos where id = b;
  perform pg_temp.igual('1: B lleva Q50 pagados', v, 50::numeric);
  select pendiente, fecha_pagado into v, f from v_pedidos where id = b;
  perform pg_temp.igual('1: B debe Q50', v, 50::numeric);
  perform pg_temp.igual('1: B sin fecha de pago', f, null::date);
  select saldo into v from v_saldos where cliente_id = c1;
  perform pg_temp.igual('1: saldo Q50', v, 50::numeric);

  -- Caso 2
  insert into abonos (cliente_id, fecha, monto) values (c2, '2026-01-01', 100);
  select saldo into v from v_saldos where cliente_id = c2;
  perform pg_temp.igual('2: a favor Q100', v, -100::numeric);

  -- Caso 3
  a := pg_temp.pedido(c2, '2026-01-08', '{80}');
  select pendiente, fecha_pagado into v, f from v_pedidos where id = a;
  perform pg_temp.igual('3: pedido pagado', v, 0::numeric);
  perform pg_temp.igual('3: pagado el día del pedido', f, '2026-01-08'::date);
  select saldo into v from v_saldos where cliente_id = c2;
  perform pg_temp.igual('3: a favor Q20', v, -20::numeric);

  -- Caso 4
  a := pg_temp.pedido(c4, '2026-01-01', '{100,50}');
  update pedido_detalle set cancelado = true where pedido_id = a and precio = 50;
  select total into v from v_pedidos where id = a;
  perform pg_temp.igual('4: total Q100', v, 100::numeric);
  select count(*) into n from pedido_detalle where pedido_id = a;
  perform pg_temp.igual('4: el cancelado sigue en el historial', n, 2::bigint);

  -- Caso 5
  a := pg_temp.pedido(c5, '2026-01-01', '{300}');
  insert into abonos (cliente_id, fecha, monto) values (c5, '2026-01-02', 100) returning id into x;
  select saldo into v from v_saldos where cliente_id = c5;
  perform pg_temp.igual('5: antes de anular Q200', v, 200::numeric);
  update abonos set anulado = true where id = x;
  select saldo into v from v_saldos where cliente_id = c5;
  perform pg_temp.igual('5: al anular sube a Q300', v, 300::numeric);

  -- Caso 6
  a := pg_temp.pedido(c6, '2026-01-01', '{200,100}');
  update pedido_detalle set fecha_llegada = '2026-01-05', fecha_entrega = '2026-01-06'
    where pedido_id = a and precio = 200;
  insert into abonos (cliente_id, fecha, monto) values (c6, '2026-01-07', 50);
  select saldo into v from v_saldos where cliente_id = c6;
  perform pg_temp.igual('6: saldo Q250', v, 250::numeric);
  select debe_entregado into v from v_saldos where cliente_id = c6;
  perform pg_temp.igual('6: debe de lo entregado Q150', v, 150::numeric);

  -- Inicio coincide con las listas: 50 + 100 + 300 + 250 (el saldo a favor no resta)
  select total_deben into v from v_resumen;
  perform pg_temp.igual('Inicio: total que deben', v, 700::numeric);
  select clientas_deben into n from v_resumen;
  perform pg_temp.igual('Inicio: clientas que deben', n, 4::bigint);

  -- Reintento con el mismo id: no duplica
  x := gen_random_uuid();
  perform crear_pedido(x, c6, '2026-02-01', null, jsonb_build_array(jsonb_build_object(
    'marca_id', (select id from marcas limit 1), 'producto', 'Labial', 'cantidad', 2, 'precio', 40)));
  perform crear_pedido(x, c6, '2026-02-01', null, jsonb_build_array(jsonb_build_object(
    'marca_id', (select id from marcas limit 1), 'producto', 'Labial', 'cantidad', 2, 'precio', 40)));
  select total into v from v_pedidos where id = x;
  perform pg_temp.igual('Reintento: el pedido no se duplica', v, 80::numeric);

  -- Un pedido con error no deja nada a medias
  x := gen_random_uuid();
  begin
    perform crear_pedido(x, c6, '2026-02-01', null, jsonb_build_array(jsonb_build_object(
      'marca_id', (select id from marcas limit 1), 'producto', 'Malo', 'cantidad', 0, 'precio', 40)));
  exception when check_violation then null;
  end;
  select count(*) into n from pedidos where id = x;
  perform pg_temp.igual('Error: no queda pedido a medias', n, 0::bigint);

  -- Fechas previstas (0003): se guardan sin contar como llegado ni entregado
  x := crear_pedido(gen_random_uuid(), c4, '2026-03-01', null, jsonb_build_array(
    jsonb_build_object('marca_id', (select id from marcas limit 1), 'producto', 'Tarde',
      'cantidad', 1, 'precio', 10, 'llegada_prevista', '2026-03-20', 'entrega_prevista', '2026-03-22'),
    jsonb_build_object('marca_id', (select id from marcas limit 1), 'producto', 'Pronto',
      'cantidad', 1, 'precio', 10, 'llegada_prevista', '2026-03-10')));
  select por_llegar, llegada_prevista into n, f from v_pedidos where id = x;
  perform pg_temp.igual('Previstas: siguen por llegar', n, 2::bigint);
  perform pg_temp.igual('Previstas: sale la más cercana', f, '2026-03-10'::date);

  -- Borrar no está permitido
  begin
    delete from abonos;
    raise exception 'FALLA: se pudo borrar un abono';
  exception when insufficient_privilege then
    raise notice 'OK  No se puede borrar';
  end;
end $$;

-- Otra cuenta no ve ni toca nada
select set_config('request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-00000000000b","role":"authenticated"}', true);
select pg_temp.igual('Otra cuenta no ve datos',
  (select count(*) from clientes) + (select count(*) from v_saldos)
  + (select count(*) from v_pedidos) + (select count(*) from abonos)
  + (select count(*) from v_productos_usados), 0::bigint);
select pg_temp.igual('Otra cuenta ve Q0 en Inicio', (select total_deben from v_resumen), 0::numeric);
with u as (update clientes set nombre = 'x' returning 1)
select pg_temp.igual('Otra cuenta no puede cambiar nada', (select count(*) from u), 0::bigint);

-- Sin sesión no hay acceso
set local role anon;
do $$ begin
  perform 1 from clientes;
  raise exception 'FALLA: sin sesión se pudo leer';
exception when insufficient_privilege then raise notice 'OK  Sin sesión no hay acceso';
end $$;
rollback;
