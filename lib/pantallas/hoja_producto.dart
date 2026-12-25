import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../datos/modelos.dart';
import '../datos/proveedores.dart';
import '../nucleo/errores.dart';
import '../nucleo/formatos.dart';
import '../nucleo/tema.dart';
import '../widgets/comunes.dart';
import 'hoja_marca.dart';

/// Agregar o corregir un producto. [alGuardar] hace el guardado: si falla,
/// la hoja se queda abierta con lo escrito.
class HojaProducto extends ConsumerStatefulWidget {
  const HojaProducto({
    super.key,
    required this.titulo,
    required this.alGuardar,
    this.inicial,
    this.marcaInicial,
    this.conFechas = false,
    this.boton = 'Guardar',
  });
  final String titulo;
  final String boton;
  final DatosProducto? inicial;

  /// La última marca usada, para no elegirla otra vez.
  final String? marcaInicial;
  final bool conFechas;
  final Future<void> Function(DatosProducto datos) alGuardar;

  @override
  ConsumerState<HojaProducto> createState() => _HojaProductoState();
}

class _HojaProductoState extends ConsumerState<HojaProducto> {
  final _formulario = GlobalKey<FormState>();
  late String? _marcaId = widget.inicial?.marcaId ?? widget.marcaInicial;
  late final _producto = TextEditingController(text: widget.inicial?.producto);
  late final _cantidad = TextEditingController(
    text: '${widget.inicial?.cantidad ?? 1}',
  );
  late final _precio = TextEditingController(
    text: widget.inicial == null ? '' : montoEditable(widget.inicial!.precio),
  );
  late DateTime? _llegada = widget.inicial?.fechaLlegada;
  late DateTime? _entrega = widget.inicial?.fechaEntrega;
  final _enfoqueProducto = FocusNode();
  String? _error;
  String? _errorEntrega;

  @override
  void dispose() {
    _producto.dispose();
    _cantidad.dispose();
    _precio.dispose();
    _enfoqueProducto.dispose();
    super.dispose();
  }

  int? get _numeroCantidad {
    final n = int.tryParse(_cantidad.text);
    return n != null && n > 0 ? n : null;
  }

  void _sumar(int cuanto) {
    final n = (_numeroCantidad ?? 0) + cuanto;
    if (n >= 1 && n <= 9999) setState(() => _cantidad.text = '$n');
  }

  Future<void> _nuevaMarca() async {
    final marca = await abrirHoja<Marca>(context, const HojaMarca());
    if (marca != null && mounted) setState(() => _marcaId = marca.id);
  }

  Future<void> _guardar(List<Marca> marcas) async {
    final entregaMal =
        _llegada != null && _entrega != null && _entrega!.isBefore(_llegada!);
    setState(() {
      _error = null;
      _errorEntrega = entregaMal ? 'No puede ser antes de que llegó' : null;
    });
    if (!_formulario.currentState!.validate() || entregaMal) return;
    try {
      await widget.alGuardar(
        DatosProducto(
          marcaId: _marcaId!,
          marca: marcas.firstWhere((m) => m.id == _marcaId).nombre,
          producto: _producto.text.trim(),
          cantidad: _numeroCantidad!,
          precio: leerMonto(_precio.text)!,
          fechaLlegada: _llegada,
          fechaEntrega: _entrega,
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _error = errorAlGuardar(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final letra = Theme.of(context).textTheme.bodyLarge;
    final valorMarcas = ref.watch(marcasProvider);
    final todas = valorMarcas.value ?? const <Marca>[];
    final marcas = [
      for (final m in todas)
        if (m.activa || m.id == _marcaId) m,
    ];
    final precio = leerMonto(_precio.text);
    final subtotal = precio == null || _numeroCantidad == null
        ? null
        : precio * _numeroCantidad!;

    return Form(
      key: _formulario,
      child: HojaFormulario(
        titulo: widget.titulo,
        children: [
          if (valorMarcas.hasError && todas.isEmpty)
            ErrorDeFormulario(
              'No se pudieron cargar las marcas. ${mensajeDeError(valorMarcas.error!)}',
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  // La lista llega después de abrir la hoja y puede crecer
                  key: ValueKey('$_marcaId-${marcas.length}'),
                  initialValue: marcas.any((m) => m.id == _marcaId)
                      ? _marcaId
                      : null,
                  isExpanded: true,
                  style: letra?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                  decoration: const InputDecoration(labelText: 'Marca'),
                  items: [
                    for (final m in marcas)
                      DropdownMenuItem(
                        value: m.id,
                        child: Text(m.nombre, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (id) => setState(() => _marcaId = id),
                  validator: (id) =>
                      id == null ? 'Elige la marca o crea una nueva' : null,
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: _nuevaMarca,
                child: const Text('Nueva'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _producto,
            focusNode: _enfoqueProducto,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            onChanged: (_) => setState(() {}),
            style: letra,
            decoration: const InputDecoration(labelText: 'Producto'),
            validator: (t) =>
                (t ?? '').trim().isEmpty ? 'Escribe el producto' : null,
          ),
          if (_marcaId != null)
            _Sugerencias(
              marcaId: _marcaId!,
              escrito: _producto.text,
              alElegir: (u) => setState(() {
                _producto.text = u.producto;
                _precio.text = montoEditable(u.precio);
                _enfoqueProducto.unfocus();
              }),
            ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconButton.outlined(
                tooltip: 'Quitar uno',
                iconSize: 26,
                padding: const EdgeInsets.all(14),
                onPressed: (_numeroCantidad ?? 1) > 1 ? () => _sumar(-1) : null,
                icon: const Icon(Icons.remove),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 78,
                child: TextFormField(
                  controller: _cantidad,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(4),
                  ],
                  onChanged: (_) => setState(() {}),
                  style: letra,
                  decoration: const InputDecoration(labelText: 'Cant.'),
                  validator: (_) => _numeroCantidad == null ? 'Falta' : null,
                ),
              ),
              const SizedBox(width: 6),
              IconButton.outlined(
                tooltip: 'Agregar uno',
                iconSize: 26,
                padding: const EdgeInsets.all(14),
                onPressed: () => _sumar(1),
                icon: const Icon(Icons.add),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CampoMonto(
                  controlador: _precio,
                  etiqueta: 'Precio c/u',
                  permitirCero: true,
                  alCambiar: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          if (widget.conFechas) ...[
            const SizedBox(height: 14),
            CampoFecha(
              etiqueta: 'Llegó el',
              fecha: _llegada,
              sePuedeQuitar: true,
              alCambiar: (f) => setState(() => _llegada = f),
            ),
            const SizedBox(height: 14),
            CampoFecha(
              etiqueta: 'Se entregó el',
              fecha: _entrega,
              sePuedeQuitar: true,
              error: _errorEntrega,
              alCambiar: (f) => setState(() => _entrega = f),
            ),
          ],
          const SizedBox(height: 18),
          ErrorDeFormulario(_error),
          BotonAccion(
            texto: subtotal == null
                ? widget.boton
                : '${widget.boton} · ${formatoQ(subtotal)}',
            accion: () => _guardar(todas),
          ),
        ],
      ),
    );
  }
}

/// Productos ya pedidos de esa marca, con su último precio.
class _Sugerencias extends ConsumerWidget {
  const _Sugerencias({
    required this.marcaId,
    required this.escrito,
    required this.alElegir,
  });
  final String marcaId;
  final String escrito;
  final ValueChanged<ProductoUsado> alElegir;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Es solo una ayuda: si no carga, se puede seguir escribiendo
    final usados =
        ref.watch(productosUsadosProvider(marcaId)).value ?? const [];
    final buscado = paraBuscar(escrito);
    final lista = [
      for (final u in usados)
        if (paraBuscar(u.producto).contains(buscado) &&
            paraBuscar(u.producto) != buscado)
          u,
    ].take(4);
    if (lista.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final u in lista)
            ActionChip(
              avatar: const Icon(
                Icons.history,
                size: 18,
                color: Colores.apagado,
              ),
              label: Text('${u.producto} · ${formatoQ(u.precio)}'),
              labelStyle: const TextStyle(
                fontSize: 15,
                color: Color(0xFF3A2F34),
              ),
              onPressed: () => alElegir(u),
            ),
        ],
      ),
    );
  }
}
