import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../datos/proveedores.dart';
import '../nucleo/formatos.dart';
import '../nucleo/tema.dart';
import '../widgets/comunes.dart';
import 'elegir_clienta.dart';

/// Registrar un abono. Sin [clienteId], primero se elige la clienta.
class HojaAbono extends ConsumerStatefulWidget {
  const HojaAbono({super.key, this.clienteId, this.nombre});
  final String? clienteId;
  final String? nombre;

  @override
  ConsumerState<HojaAbono> createState() => _HojaAbonoState();
}

class _HojaAbonoState extends ConsumerState<HojaAbono> {
  final _formulario = GlobalKey<FormState>();
  final _id = const Uuid().v4();
  final _monto = TextEditingController();
  final _notas = TextEditingController();
  late String? _clienteId = widget.clienteId;
  late String? _nombre = widget.nombre;
  DateTime _fecha = hoy();
  String? _error;
  String? _errorClienta;

  @override
  void dispose() {
    _monto.dispose();
    _notas.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    setState(() {
      _error = null;
      _errorClienta = _clienteId == null ? 'Elige la clienta' : null;
    });
    if (!_formulario.currentState!.validate() || _clienteId == null) return;
    final monto = leerMonto(_monto.text)!;
    final mensajero = ScaffoldMessenger.of(context);
    try {
      final yaEstaba = await ref
          .read(repositorioProvider)
          .registrarAbono(
            id: _id,
            clienteId: _clienteId!,
            fecha: _fecha,
            monto: monto,
            notas: _notas.text,
          );
      ref.read(versionProvider.notifier).actualizar();
      if (!mounted) return;
      Navigator.pop(context, true);
      avisarCon(
        mensajero,
        yaEstaba
            ? yaEstabaGuardado
            : 'Abono de ${formatoQ(monto)} guardado a $_nombre.',
      );
    } catch (e) {
      if (mounted) setState(() => _error = errorAlGuardar(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final letra = Theme.of(context).textTheme.bodyLarge;
    final saldo = ref
        .watch(clientasProvider)
        .value
        ?.where((c) => c.id == _clienteId)
        .firstOrNull
        ?.saldo
        .saldo;
    final monto = leerMonto(_monto.text) ?? 0;

    return Form(
      key: _formulario,
      child: HojaFormulario(
        titulo: 'Registrar abono',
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
          if (saldo != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: TextoSaldo(saldo)),
                if (saldo > 0)
                  TextButton(
                    onPressed: () =>
                        setState(() => _monto.text = montoEditable(saldo)),
                    child: const Text('Pagó todo'),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          CampoMonto(
            controlador: _monto,
            etiqueta: 'Monto',
            alCambiar: (_) => setState(() {}),
          ),
          if (saldo != null && monto > 0 && monto > saldo)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Es más de lo que debe. Lo que sobre le queda a favor para su próximo pedido.',
                style: TextStyle(fontSize: 15, color: Colores.aFavor),
              ),
            ),
          const SizedBox(height: 14),
          CampoFecha(
            etiqueta: 'Fecha',
            fecha: _fecha,
            alCambiar: (f) => setState(() => _fecha = f ?? _fecha),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _notas,
            textCapitalization: TextCapitalization.sentences,
            style: letra,
            decoration: const InputDecoration(labelText: 'Notas (opcional)'),
          ),
          const SizedBox(height: 18),
          ErrorDeFormulario(_error),
          BotonAccion(texto: 'Guardar abono', accion: _guardar),
        ],
      ),
    );
  }
}
