import 'dart:async';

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
import 'hoja_producto.dart';

class PantallaNuevoPedido extends ConsumerStatefulWidget {
  const PantallaNuevoPedido({super.key, this.clienteId});

  /// Cuando se abre desde la ficha de una clienta.
  final String? clienteId;

  @override
  ConsumerState<PantallaNuevoPedido> createState() =>
      _PantallaNuevoPedidoState();
}

class _PantallaNuevoPedidoState extends ConsumerState<PantallaNuevoPedido> {
  final _id = const Uuid().v4();
  final _notas = TextEditingController();
  final _productos = <DatosProducto>[];
  late String? _clienteId = widget.clienteId;
  String? _nombre;
  DateTime _fecha = hoy();

  /// Para todos los productos; en cada uno se pueden cambiar después.
  DateTime? _llegada;
  DateTime? _entrega;
  String? _errorEntrega;
  bool _reintento = false;
  bool _guardado = false;
  String? _error;
  String? _errorClienta;

  int get _total => _productos.fold(0, (s, p) => s + p.subtotal);
  bool get _hayAlgo =>
      !_guardado &&
      (_productos.isNotEmpty ||
          _notas.text.isNotEmpty ||
          _llegada != null ||
          _entrega != null);

  @override
  void dispose() {
    _notas.dispose();
    super.dispose();
  }

  Future<void> _agregar() => abrirHoja<void>(
    context,
    HojaProducto(
      titulo: 'Agregar producto',
      boton: 'Agregar',
      marcaInicial: _productos.lastOrNull?.marcaId,
      alGuardar: (d) async => setState(() {
        _productos.add(d);
        _error = null;
      }),
    ),
  );

  Future<void> _editar(int i) => abrirHoja<void>(
    context,
    HojaProducto(
      titulo: 'Editar producto',
      inicial: _productos[i],
      alGuardar: (d) async => setState(() => _productos[i] = d),
    ),
  );

  Future<void> _guardar() async {
    final entregaMal =
        _llegada != null && _entrega != null && _entrega!.isBefore(_llegada!);
    setState(() {
      _errorEntrega = entregaMal ? 'No puede ser antes de la llegada' : null;
      _errorClienta = _clienteId == null ? 'Elige la clienta' : null;
      _error = _productos.isEmpty
          ? 'Agrega al menos un producto.'
          : entregaMal
          ? 'Revisa la fecha de entrega.'
          : null;
    });
    if (_clienteId == null || _productos.isEmpty || entregaMal) return;
    try {
      final yaEstaba = await ref
          .read(repositorioProvider)
          .crearPedido(
            id: _id,
            clienteId: _clienteId!,
            fecha: _fecha,
            productos: [
              for (final p in _productos)
                p.conFechas(llegada: _llegada, entrega: _entrega),
            ],
            notas: _notas.text,
            reintento: _reintento,
          );
      ref.read(versionProvider.notifier).actualizar();
      if (!mounted) return;
      setState(() => _guardado = true);
      unawaited(_alTerminar(yaEstaba));
    } catch (e) {
      _reintento = true;
      if (mounted) setState(() => _error = errorAlGuardar(e));
    }
  }

  Future<void> _alTerminar(bool yaEstaba) async {
    final abonar = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.check_circle, color: Colores.aFavor, size: 40),
        title: const Text('Pedido guardado'),
        content: Text(
          yaEstaba
              ? yaEstabaGuardado
              : '$_nombre pidió ${formatoQ(_total)}. ¿Te dio algún abono?',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        actionsOverflowButtonSpacing: 4,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(yaEstaba ? 'Ver pedido' : 'Todavía no'),
          ),
          if (!yaEstaba)
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Registrar abono'),
            ),
        ],
      ),
    );
    if (!mounted) return;
    if (abonar == true) {
      await abrirHoja<bool>(
        context,
        HojaAbono(clienteId: _clienteId, nombre: _nombre),
      );
    }
    if (mounted) context.pushReplacement('/pedidos/$_id');
  }

  Future<void> _salir() async {
    final salir = await confirmar(
      context,
      titulo: '¿Salir sin guardar?',
      texto: 'Este pedido todavía no se ha guardado y se perderá lo que escribiste.',
      si: 'Salir sin guardar',
      no: 'Seguir aquí',
    );
    if (!salir || !mounted) return;
    setState(() => _guardado = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.canPop() ? context.pop() : context.go('/pedidos');
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_clienteId != null && _nombre == null) {
      _nombre = ref
          .watch(clientasProvider)
          .value
          ?.where((c) => c.id == _clienteId)
          .firstOrNull
          ?.nombre;
    }
    return PopScope(
      canPop: !_hayAlgo,
      onPopInvokedWithResult: (salio, _) {
        if (!salio) _salir();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Nuevo pedido')),
        body: Contenido(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              CampoClienta(
                nombre: _nombre,
                error: _errorClienta,
                alElegir: (c) => setState(() {
                  _clienteId = c.id;
                  _nombre = c.nombre;
                  _errorClienta = null;
                }),
              ),
              const SizedBox(height: 14),
              CampoFecha(
                etiqueta: 'Fecha del pedido',
                fecha: _fecha,
                alCambiar: (f) => setState(() => _fecha = f ?? _fecha),
              ),
              const SizedBox(height: 14),
              CampoFecha(
                etiqueta: 'Llegada (opcional)',
                fecha: _llegada,
                sePuedeQuitar: true,
                conFuturo: true,
                alCambiar: (f) => setState(() => _llegada = f),
              ),
              const SizedBox(height: 14),
              CampoFecha(
                etiqueta: 'Entrega (opcional)',
                fecha: _entrega,
                sePuedeQuitar: true,
                conFuturo: true,
                error: _errorEntrega,
                alCambiar: (f) => setState(() {
                  _entrega = f;
                  _errorEntrega = null;
                }),
              ),
              const SizedBox(height: 8),
              const Text(
                'Valen para todos los productos. Después puedes cambiarlas en '
                'cada uno.',
                style: TextStyle(fontSize: 15, color: Colores.apagado),
              ),
              const TituloSeccion('Productos'),
              for (final (i, p) in _productos.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.only(left: 14, right: 4),
                      title: Text(
                        p.producto,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      subtitle: Text(
                        '${p.marca}  ·  ${p.cantidad}\u00A0x\u00A0${formatoQ(p.precio)}',
                        style: const TextStyle(fontSize: 16),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            formatoQ(p.subtotal),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          IconButton(
                            tooltip: 'Quitar ${p.producto}',
                            icon: const Icon(Icons.close),
                            onPressed: () =>
                                setState(() => _productos.removeAt(i)),
                          ),
                        ],
                      ),
                      onTap: () => _editar(i),
                    ),
                  ),
                ),
              OutlinedButton.icon(
                onPressed: _agregar,
                icon: const Icon(Icons.add),
                label: const Text('Agregar producto'),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _notas,
                maxLines: 2,
                onChanged: (_) => setState(() {}),
                textCapitalization: TextCapitalization.sentences,
                style: Theme.of(context).textTheme.bodyLarge,
                decoration: const InputDecoration(
                  labelText: 'Notas (opcional)',
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: Material(
          color: Colores.claro,
          elevation: 4,
          child: SafeArea(
            child: FijoArriba(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 6),
                  ErrorDeFormulario(_error),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Total',
                              style: TextStyle(
                                fontSize: 15,
                                color: Colores.apagado,
                              ),
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                formatoQ(_total),
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall,
                              ),
                            ),
                          ],
                        ),
                      ),
                      BotonAccion(
                        texto: 'Guardar pedido',
                        accion: _guardado ? null : _guardar,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
