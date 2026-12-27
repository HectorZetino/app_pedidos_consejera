# PLANO: App de pedidos por catálogo

Documento guía para construir la app con Claude Code. Nombre de trabajo: `pedidos_catalogo`.

> **Cambio del 25/12/2026:** la app guarda los datos en el propio equipo, sin
> Supabase, y se prueba con GitHub Pages y un APK creado por GitHub. Las secciones
> 3, 5, 6, 8 y 9 ya lo reflejan. La sección 4 queda para cuando haga falta
> compartir datos entre equipos (ver `docs/SUPABASE.md`).

## 1. Qué es y para quién

Una consejera de ventas por catálogo toma pedidos de varias marcas. Hoy apunta a mano quién pidió, qué pidió, cuánto vale, cuándo lo pidió, cuándo lo entregó y quién le ha pagado. La app reemplaza ese cuaderno.

La usa una sola persona, desde su teléfono Android y desde el navegador. Debe ser sencilla: letra grande, pocos campos y botones claros.

**La app debe responder rápido a tres preguntas:**

1. ¿Quién me debe y cuánto?
2. ¿Qué me falta entregar?
3. ¿Qué pidió esta clienta y qué me ha pagado?

## 2. Reglas del negocio

1. Un pedido pertenece a una clienta y tiene uno o más productos.
2. Cada producto lleva marca, descripción, cantidad y precio unitario.
3. **La llegada y la entrega se marcan por producto**, no por pedido, porque un pedido puede traer marcas que llegan en días distintos. Un botón "Marcar todo" evita hacerlo uno por uno. Cada fecha se elige en un calendario y se puede cambiar o quitar. Si es futura, es solo prevista: no cuenta como llegado ni entregado hasta marcarlo. La sección Calendario muestra día por día llegadas, entregas, pedidos y abonos.
4. Un producto puede cancelarse (agotado o la clienta se arrepintió). Queda en el historial, pero no suma a la deuda.
5. Los pagos se registran como **abonos de la clienta**, con monto y fecha. Pueden ser antes o después de la entrega, completos o parciales.
6. Los abonos cubren primero el pedido más antiguo. Este reparto se calcula; no se guarda.
7. El saldo es de la clienta y se arrastra sin límite de tiempo.
8. Si abonó más de lo que debe, tiene **saldo a favor**, que cubre sola el siguiente pedido.
9. La deuda cuenta desde que se hace el pedido. Aparte se muestra cuánto debe de lo que **ya se le entregó**, que es lo más urgente de cobrar.
10. Un pedido queda pagado cuando los abonos lo cubren completo. Esa fecha se calcula sola.
11. Pedidos y abonos no se borran: se anulan.
12. Moneda: quetzales (Q), con dos decimales. Fechas en formato dd/mm/aaaa.

**Fuera de alcance:** temporadas, inventario, fotos de catálogo, comisiones o ganancia, facturación y varios usuarios.

## 3. Tecnología

| Parte | Elección |
|---|---|
| App | Flutter, un solo código para Android y web |
| Datos | En el equipo: archivo en Android, IndexedDB en la web (sembast) |
| Estado | Riverpod |
| Navegación | go_router, con rutas tipo `#` para GitHub Pages |
| Formatos | intl, configuración regional `es_GT` |
| Web | GitHub Pages, publicada con GitHub Actions |
| Android | APK creado con GitHub Actions, instalado directamente |

El teléfono y la web **no comparten datos**, y se pierden si se quita la app o se borran los datos del navegador. Por eso hay respaldo y restauración desde un archivo. Si algo no se puede guardar, la app debe avisar y conservar lo escrito en el formulario; nunca aparentar que guardó.

## 4. Base de datos (solo si se usa Supabase)

Guardar como `supabase/migrations/0001_inicial.sql`.

```sql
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
```

## 5. Pantallas

Menú inferior en el teléfono y lateral en pantallas anchas: **Inicio, Pedidos, Clientas, Me deben**.

1. **Entrar.** Solo con Supabase. Sin él, la app abre directo en Inicio.
2. **Inicio.** Total que le deben, productos por entregar y productos por llegar. Botones grandes: "Nuevo pedido" y "Registrar abono".
3. **Nuevo pedido.** Clienta (buscar o crear ahí mismo), fecha (hoy por defecto) y productos. Al escribir un producto, sugerir los usados antes con esa marca y su último precio, que se puede cambiar. Total siempre visible. Opción de registrar un abono al terminar.
4. **Pedidos.** Lista con filtros: por llegar, por entregar, entregado sin pagar, pagado, todos. Búsqueda por clienta.
5. **Detalle del pedido.** Productos con su estado, botones para marcar llegada y entrega (por producto o todo), editar, cancelar producto y anular pedido.
6. **Clientas.** Lista con búsqueda y saldo de cada una.
7. **Ficha de la clienta.** Saldo en grande, pedidos, abonos y botón "Registrar abono".
8. **Me deben.** De mayor a menor saldo, con lo que debe de lo ya entregado y la fecha del último abono. Botón para abrir WhatsApp con un recordatorio amable ya escrito; ella decide si lo envía.
9. **Ajustes.** Marcas, guardar y restaurar respaldo, y exportar datos a CSV.

## 6. Etapas

Trabajar una etapa a la vez. No pasar a la siguiente hasta cumplir "Listo cuando".

**Etapa 1. Base.** Proyecto Flutter, guardado en el equipo y menú.
*Listo cuando:* lo guardado sigue ahí al cerrar la app y volver a abrirla, en Android y en web.

**Etapa 2. Clientas y marcas.** Crear, editar, buscar y desactivar.
*Listo cuando:* una clienta nueva aparece en la lista y se encuentra al buscarla.

**Etapa 3. Pedidos.** Crear, listar, filtrar, editar, marcar llegada y entrega, cancelar y anular.
*Listo cuando:* un pedido con dos marcas puede tener un producto entregado y otro por llegar.

**Etapa 4. Abonos y saldos.** Registrar y anular abonos, ficha de la clienta y "Me deben".
*Listo cuando:* pasan todos los casos de la sección 7.

**Etapa 5. Inicio y ajustes.** Resumen, WhatsApp, respaldo y exportación CSV.
*Listo cuando:* los totales de Inicio coinciden con las listas y un respaldo se restaura en otro equipo.

**Etapa 6. Publicación.** APK firmado y web en GitHub Pages.
*Listo cuando:* ella la usa con pedidos reales en su teléfono y entra a la web desde otro equipo.

## 7. Casos de prueba de saldos

| Caso | Resultado esperado |
|---|---|
| Pedido A de Q200, pedido B de Q100, abono de Q250 | A pagado; B con Q50 pagados y Q50 pendientes; saldo Q50 |
| Abono de Q100 sin pedidos | Saldo a favor de Q100 |
| Ese saldo a favor y luego un pedido de Q80 | Pedido pagado; saldo a favor de Q20 |
| Pedido de Q150 con un producto de Q50 cancelado | Total Q100 |
| Se anula un abono de Q100 | La deuda sube Q100 |
| Pedido de Q300, entregado Q200, abonado Q50 | Saldo Q250; debe de lo entregado Q150 |

## 8. Publicación y seguridad

- Compilar la web con `flutter build web --release --base-href /NOMBRE_DEL_REPO/`.
- La página es pública, pero los datos no: cada navegador guarda los suyos y nada se sube.
- Si se usa Supabase, en la app solo va la clave pública. **Nunca** la `service_role` ni la contraseña de la base.
- No subir al repositorio la llave de firma de Android. Guardar una copia: sin ella no se puede actualizar la app instalada.
- Guardar un respaldo cada semana desde Ajustes. El CSV es para Excel; no se puede restaurar.

## 9. Instrucciones para Claude Code

1. Lee este documento completo antes de escribir código y plantea tus dudas primero.
2. Trabaja solo en la etapa indicada. Al terminar, resume qué hiciste y cómo probarlo.
3. Los saldos se calculan en un solo lugar, `lib/datos/local/calculos.dart`, con las mismas cuentas que `v_pedidos` y `v_saldos`.
4. Todo cambio a la base va en una migración nueva; no edites las ya aplicadas.
5. Textos de la app en español sencillo. Los errores deben decir qué pasó y qué hacer.
6. Ejecuta `flutter analyze` y las pruebas antes de dar una etapa por terminada.
7. No agregues funciones fuera de alcance sin consultarlo.

**Primer mensaje sugerido:**

> Lee PLANO.md completo. Dime tus dudas y, cuando estén resueltas, desarrolla únicamente la Etapa 1.
