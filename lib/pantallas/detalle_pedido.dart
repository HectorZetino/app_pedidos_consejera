import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../datos/modelos.dart';
import '../datos/proveedores.dart';
import '../nucleo/formatos.dart';
import '../nucleo/tema.dart';
import '../widgets/comunes.dart';
import 'elegir_clienta.dart';
import 'hoja_abono.dart';
import 'hoja_fecha.dart';
import 'hoja_producto.dart';

class PantallaDetallePedido extends ConsumerWidget {
  const PantallaDetallePedido({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final valor = ref.watch(pedidoProvider(id));
    final pedido = valor.value;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pedido'),
        actions: [
          const BotonActualizar(),
          if (pedido != null && !pedido.anulado)
            PopupMenuButton<VoidCallback>(
              tooltip: 'Más opciones',
              onSelected: (accion) => accion(),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: () =>
                      abrirHoja<void>(context, _HojaEditarPedido(pedido)),
                  child: const Text('Editar clienta, fecha o notas'),
                ),
                PopupMenuItem(
                  value: () => _anular(context, ref, pedido),
                  child: const Text('Anular pedido'),
                ),
              ],
            ),
        ],
      ),
      body: VerDatos(valor: valor, builder: (p) => _Detalle(p)),
    );
  }

  Future<void> _anular(
    BuildContext context,
    WidgetRef ref,
    DetallePedido p,
  ) async {
    final si = await confirmar(
      context,
      titulo: '¿Anular este pedido?',
      texto:
          'Los ${formatoQ(p.vigente!.total)} dejarán de sumar a la deuda de ${p.clienta}. '
          'Queda en su historial, pero ya no se puede cambiar.',
      si: 'Sí, anular',
    );
    if (!si || !context.mounted) return;
    await hacerCambio(
      context,
      ref,
      () => ref.read(repositorioProvider).anularPedido(p.id),
      exito: 'Pedido anulado.',
    );
  }
}

class _Detalle extends ConsumerWidget {
  const _Detalle(this.pedido);
  final DetallePedido pedido;

  Future<void> _aTodos(
    BuildContext context,
    WidgetRef ref,
    Paso paso,
    List<ProductoPedido> productos,
  ) async {
    final elegida = await elegirFecha(
      context,
      paso: paso,
      titulo: paso == Paso.llegada ? '¿Cuándo llegó?' : '¿Cuándo entregaste?',
      desde: paso == Paso.llegada
          ? null
          : productos
                .map((x) => x.fechaLlegada!)
                .reduce((a, b) => a.isAfter(b) ? a : b),
    );
    if (elegida == null || !context.mounted) return;
    await _ponerFecha(
      context,
      ref,
      paso,
      [for (final x in productos) x.id],
      elegida.fecha,
      cuenta(productos.length, 'producto', 'productos'),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = pedido;
    final v = p.vigente;
    final repo = ref.read(repositorioProvider);
    List<ProductoPedido> enEstado(EstadoProducto e) => [
      for (final x in p.productos)
        if (x.estado == e) x,
    ];
    final porLlegar = enEstado(EstadoProducto.porLlegar);
    final porEntregar = enEstado(EstadoProducto.porEntregar);

    return ListaActualizable(
      children: [
        if (p.anulado)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Etiqueta(
              'Pedido anulado: no suma a la deuda',
              color: Colores.apagado,
              icono: Icons.block,
            ),
          ),
        Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                title: Text(
                  p.clienta,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                subtitle: Text(
                  'Pedido del ${formatoFecha(p.fecha)}',
                  style: const TextStyle(fontSize: 16),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/clientas/${p.clienteId}'),
              ),
              if (p.notas != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Text(
                    p.notas!,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              if (v != null) ...[
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      _Linea('Total', formatoQ(v.total)),
                      const SizedBox(height: 6),
                      _Linea('Pagado', formatoQ(v.pagado)),
                      const SizedBox(height: 6),
                      if (v.fechaPagado != null)
                        _Linea(
                          'Pagado completo el',
                          formatoFecha(v.fechaPagado!),
                          color: Colores.aFavor,
                        )
                      else
                        _Linea(
                          'Pendiente',
                          formatoQ(v.pendiente),
                          color: v.pendiente > 0 ? Colores.debe : null,
                        ),
                      const SizedBox(height: 14),
                      BarraPagado(pagado: v.pagado, total: v.total),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const TituloSeccion('Productos'),
        if (!p.anulado && porLlegar.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: BotonAccion(
              texto: 'Llegó todo (${porLlegar.length})',
              icono: Icons.local_shipping_outlined,
              principal: false,
              accion: () => _aTodos(context, ref, Paso.llegada, porLlegar),
            ),
          ),
        if (!p.anulado && porEntregar.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: BotonAccion(
              texto: 'Entregué todo lo que llegó (${porEntregar.length})',
              icono: Icons.done_all,
              principal: false,
              accion: () => _aTodos(context, ref, Paso.entrega, porEntregar),
            ),
          ),
        for (final x in p.productos) _TarjetaProducto(x, bloqueado: p.anulado),
        if (!p.anulado) ...[
          const SizedBox(height: 4),
          OutlinedButton.icon(
            onPressed: () {
              final nuevoId = const Uuid().v4();
              abrirHoja<void>(
                context,
                HojaProducto(
                  titulo: 'Agregar producto',
                  boton: 'Agregar',
                  marcaInicial: p.productos.lastOrNull?.marcaId,
                  alGuardar: (d) async {
                    // Si era un reintento, se deja con lo último que escribió
                    if (await repo.agregarProducto(nuevoId, p.id, d)) {
                      await repo.editarProducto(nuevoId, d);
                    }
                    ref.read(versionProvider.notifier).actualizar();
                  },
                ),
              );
            },
            icon: const Icon(Icons.add),
            label: const Text('Agregar producto'),
          ),
          if (v!.pendiente > 0) ...[
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: () => abrirHoja<bool>(
                context,
                HojaAbono(clienteId: p.clienteId, nombre: p.clienta),
              ),
              icon: const Icon(Icons.payments_outlined),
              label: const Text('Registrar abono'),
            ),
          ],
        ],
      ],
    );
  }
}

/// La fecha en que pasó y la prevista. De algo ya entregado no se espera llegada.
(DateTime?, DateTime?) _fechas(ProductoPedido x, Paso paso) => switch (paso) {
  Paso.llegada => (
    x.fechaLlegada,
    x.fechaEntrega == null ? x.llegadaPrevista : null,
  ),
  Paso.entrega => (x.fechaEntrega, x.entregaPrevista),
};

/// Guarda la fecha y avisa cómo quedó: hecho, previsto o sin fecha.
Future<void> _ponerFecha(
  BuildContext context,
  WidgetRef ref,
  Paso paso,
  List<String> ids,
  DateTime? fecha,
  String que,
) {
  final repo = ref.read(repositorioProvider);
  final f = pasoConFecha(fecha);
  return hacerCambio(
    context,
    ref,
    () => switch (paso) {
      Paso.llegada => repo.marcarLlegada(ids, fecha),
      Paso.entrega => repo.marcarEntrega(ids, fecha),
    },
    exito: fecha == null
        ? '$que: sin fecha de ${paso.nombre.toLowerCase()}.'
        : f.prevista != null
        ? '$que: ${paso.nombre.toLowerCase()} prevista para el ${formatoFecha(fecha)}.'
        : '$que: ${paso.nombre.toLowerCase()} el ${formatoFecha(fecha)}.',
  );
}

class _Linea extends StatelessWidget {
  const _Linea(this.texto, this.valor, {this.color});
  final String texto;
  final String valor;
  final Color? color;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(texto, style: Theme.of(context).textTheme.bodyLarge),
      ),
      Text(
        valor,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(color: color),
      ),
    ],
  );
}

class _TarjetaProducto extends ConsumerWidget {
  const _TarjetaProducto(this.producto, {required this.bloqueado});
  final ProductoPedido producto;
  final bool bloqueado;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final x = producto;
    final tachado = x.cancelado ? TextDecoration.lineThrough : null;
    final siguiente = bloqueado
        ? null
        : switch (x.estado) {
            EstadoProducto.porLlegar => Paso.llegada,
            EstadoProducto.porEntregar => Paso.entrega,
            _ => null,
          };

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 4, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            x.producto,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  decoration: tachado,
                                  color: x.cancelado ? Colores.apagado : null,
                                ),
                          ),
                          Text(
                            '${x.marca}  ·  ${x.cantidad}\u00A0x\u00A0${formatoQ(x.precio)}',
                            style: const TextStyle(
                              fontSize: 16,
                              color: Colores.apagado,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Padding(
                    padding: EdgeInsets.only(top: 6, right: bloqueado ? 10 : 0),
                    child: Text(
                      formatoQ(x.subtotal),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        decoration: tachado,
                        color: x.cancelado ? Colores.apagado : null,
                      ),
                    ),
                  ),
                  if (!bloqueado) _menu(context, ref),
                ],
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: switch (x.estado) {
                        EstadoProducto.porLlegar => const Etiqueta(
                          'Por llegar',
                          color: Colores.porLlegar,
                          icono: Icons.local_shipping_outlined,
                        ),
                        EstadoProducto.porEntregar => const Etiqueta(
                          'Por entregar',
                          color: Colores.porEntregar,
                          icono: Icons.inventory_2_outlined,
                        ),
                        EstadoProducto.entregado => const Etiqueta(
                          'Entregado',
                          color: Colores.aFavor,
                          icono: Icons.done_all,
                        ),
                        EstadoProducto.cancelado => const Etiqueta(
                          'Cancelado: no suma',
                          color: Colores.apagado,
                          icono: Icons.block,
                        ),
                      },
                    ),
                    if (!x.cancelado) ...[
                      const SizedBox(height: 12),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final paso in Paso.values) ...[
                              if (paso != Paso.values.first)
                                const SizedBox(width: 8),
                              Expanded(
                                child: _CuadroFecha(
                                  x,
                                  paso,
                                  alTocar: bloqueado
                                      ? null
                                      : () => _elegir(context, ref, paso),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    if (siguiente != null) ...[
                      const SizedBox(height: 10),
                      BotonAccion(
                        texto: siguiente.boton,
                        accion: () => _ponerFecha(
                          context,
                          ref,
                          siguiente,
                          [x.id],
                          hoy(),
                          x.producto,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _elegir(BuildContext context, WidgetRef ref, Paso paso) async {
    final x = producto;
    final llegada = paso == Paso.llegada;
    final (real, prevista) = _fechas(x, paso);
    final elegida = await elegirFecha(
      context,
      paso: paso,
      titulo: '${paso.nombre} de ${x.producto}',
      actual: real ?? prevista,
      esPrevista: real == null && prevista != null,
      desde: llegada ? null : x.fechaLlegada,
      hasta: llegada ? x.fechaEntrega : null,
    );
    if (elegida == null || !context.mounted) return;
    await _ponerFecha(context, ref, paso, [x.id], elegida.fecha, x.producto);
  }

  Widget _menu(BuildContext context, WidgetRef ref) {
    final x = producto;
    final repo = ref.read(repositorioProvider);
    void cambio(Future<void> Function() f, String exito) =>
        hacerCambio(context, ref, f, exito: exito);

    return PopupMenuButton<VoidCallback>(
      tooltip: 'Opciones de ${x.producto}',
      onSelected: (accion) => accion(),
      itemBuilder: (_) => [
        if (x.estado == EstadoProducto.porLlegar)
          PopupMenuItem(
            value: () => cambio(
              () => repo.marcarEntrega([x.id], hoy()),
              '${x.producto}: entregado hoy.',
            ),
            child: const Text('Ya lo entregué'),
          ),
        if (x.estado == EstadoProducto.porEntregar)
          PopupMenuItem(
            value: () => cambio(
              () => repo.marcarLlegada([x.id], null),
              '${x.producto} vuelve a "por llegar".',
            ),
            child: const Text('Todavía no ha llegado'),
          ),
        if (x.estado == EstadoProducto.entregado)
          PopupMenuItem(
            value: () => cambio(
              () => repo.marcarEntrega([x.id], null),
              '${x.producto} ya no está como entregado.',
            ),
            child: const Text('Todavía no lo entrego'),
          ),
        if (!x.cancelado)
          PopupMenuItem(
            value: () => abrirHoja<void>(
              context,
              HojaProducto(
                titulo: 'Editar producto',
                inicial: DatosProducto(
                  marcaId: x.marcaId,
                  marca: x.marca,
                  producto: x.producto,
                  cantidad: x.cantidad,
                  precio: x.precio,
                ),
                alGuardar: (d) async {
                  await repo.editarProducto(x.id, d);
                  ref.read(versionProvider.notifier).actualizar();
                },
              ),
            ),
            child: const Text('Editar'),
          ),
        if (!x.cancelado)
          PopupMenuItem(
            value: () async {
              final si = await confirmar(
                context,
                titulo: '¿Cancelar ${x.producto}?',
                texto:
                    'Los ${formatoQ(x.subtotal)} dejan de sumar a la deuda. '
                    'El producto queda en el historial.',
                si: 'Sí, cancelar',
              );
              if (si && context.mounted) {
                cambio(
                  () => repo.cancelarProducto(x.id, true),
                  '${x.producto} cancelado.',
                );
              }
            },
            child: const Text('Cancelar producto'),
          ),
        if (x.cancelado)
          PopupMenuItem(
            value: () => cambio(
              () => repo.cancelarProducto(x.id, false),
              '${x.producto} vuelve a sumar.',
            ),
            child: const Text('Quitar la cancelación'),
          ),
      ],
    );
  }
}

/// La fecha de llegada o de entrega de un producto; al tocarla se cambia.
class _CuadroFecha extends StatelessWidget {
  const _CuadroFecha(this.producto, this.paso, {required this.alTocar});
  final ProductoPedido producto;
  final Paso paso;
  final VoidCallback? alTocar;

  @override
  Widget build(BuildContext context) {
    final (real, prevista) = _fechas(producto, paso);
    final fecha = real ?? prevista;
    final atrasada =
        real == null && prevista != null && prevista.isBefore(hoy());
    return Material(
      color: Colores.recuadro,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: alTocar,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconoAcento(paso.icono, tamano: 24),
                  const Spacer(),
                  if (real != null)
                    const Icon(
                      Icons.check_circle_outline,
                      size: 22,
                      color: Colores.aFavor,
                    )
                  else if (alTocar != null)
                    const Icon(
                      Icons.edit_calendar_outlined,
                      size: 20,
                      color: Colores.apagado,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                real != null
                    ? paso.hecho
                    : prevista != null
                    ? paso.prevista(prevista)
                    : paso.nombre,
                style: TextStyle(
                  fontSize: 15,
                  color: atrasada ? Colores.debe : Colores.apagado,
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  fecha != null
                      ? formatoFecha(fecha)
                      : alTocar == null
                      ? 'Sin fecha'
                      : 'Poner fecha',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: Colores.tinta,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HojaEditarPedido extends ConsumerStatefulWidget {
  const _HojaEditarPedido(this.pedido);
  final DetallePedido pedido;

  @override
  ConsumerState<_HojaEditarPedido> createState() => _HojaEditarPedidoState();
}

class _HojaEditarPedidoState extends ConsumerState<_HojaEditarPedido> {
  late String _clienteId = widget.pedido.clienteId;
  late String _nombre = widget.pedido.clienta;
  late DateTime _fecha = widget.pedido.fecha;
  late final _notas = TextEditingController(text: widget.pedido.notas);
  String? _error;

  @override
  void dispose() {
    _notas.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    setState(() => _error = null);
    try {
      await ref
          .read(repositorioProvider)
          .editarPedido(widget.pedido.id, _clienteId, _fecha, _notas.text);
      ref.read(versionProvider.notifier).actualizar();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _error = errorAlGuardar(e));
    }
  }

  @override
  Widget build(BuildContext context) => HojaFormulario(
    titulo: 'Editar pedido',
    children: [
      CampoClienta(
        nombre: _nombre,
        alElegir: (c) => setState(() {
          _clienteId = c.id;
          _nombre = c.nombre;
        }),
      ),
      const SizedBox(height: 14),
      CampoFecha(
        etiqueta: 'Fecha del pedido',
        fecha: _fecha,
        alCambiar: (f) => setState(() => _fecha = f ?? _fecha),
      ),
      const SizedBox(height: 14),
      TextField(
        controller: _notas,
        maxLines: 2,
        textCapitalization: TextCapitalization.sentences,
        style: Theme.of(context).textTheme.bodyLarge,
        decoration: const InputDecoration(labelText: 'Notas (opcional)'),
      ),
      const SizedBox(height: 18),
      ErrorDeFormulario(_error),
      BotonAccion(texto: 'Guardar', accion: _guardar),
    ],
  );
}
