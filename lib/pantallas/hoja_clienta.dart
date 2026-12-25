import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../datos/modelos.dart';
import '../datos/proveedores.dart';
import '../datos/whatsapp.dart';
import '../widgets/comunes.dart';

/// Crear o editar una clienta. Devuelve la clienta guardada.
class HojaClienta extends ConsumerStatefulWidget {
  const HojaClienta({super.key, this.clienta, this.nombreInicial = ''});
  final Clienta? clienta;
  final String nombreInicial;

  @override
  ConsumerState<HojaClienta> createState() => _HojaClientaState();
}

class _HojaClientaState extends ConsumerState<HojaClienta> {
  final _formulario = GlobalKey<FormState>();
  late final _id = widget.clienta?.id ?? const Uuid().v4();
  late final _nombre = TextEditingController(
    text: widget.clienta?.nombre ?? widget.nombreInicial,
  );
  late final _telefono = TextEditingController(text: widget.clienta?.telefono);
  late final _notas = TextEditingController(text: widget.clienta?.notas);
  String? _error;

  @override
  void dispose() {
    _nombre.dispose();
    _telefono.dispose();
    _notas.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formulario.currentState!.validate()) return;
    setState(() => _error = null);
    final repo = ref.read(repositorioProvider);
    try {
      var yaEstaba = false;
      if (widget.clienta == null) {
        yaEstaba = await repo.crearClienta(
          _id,
          _nombre.text,
          _telefono.text,
          _notas.text,
        );
        // Era un reintento: se deja con lo último que escribió
        if (yaEstaba) {
          await repo.editarClienta(
            _id,
            _nombre.text,
            _telefono.text,
            _notas.text,
          );
        }
      } else {
        await repo.editarClienta(
          _id,
          _nombre.text,
          _telefono.text,
          _notas.text,
        );
      }
      ref.read(versionProvider.notifier).actualizar();
      if (!mounted) return;
      Navigator.pop(
        context,
        Clienta(
          id: _id,
          nombre: _nombre.text.trim(),
          telefono: _telefono.text.trim(),
          notas: _notas.text.trim(),
          saldo:
              widget.clienta?.saldo ??
              Saldo(clienteId: _id, saldo: 0, debeEntregado: 0),
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _error = errorAlGuardar(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final letra = Theme.of(context).textTheme.bodyLarge;
    return Form(
      key: _formulario,
      child: HojaFormulario(
        titulo: widget.clienta == null ? 'Nueva clienta' : 'Editar clienta',
        children: [
          TextFormField(
            controller: _nombre,
            autofocus: widget.clienta == null,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            style: letra,
            decoration: const InputDecoration(labelText: 'Nombre'),
            validator: (t) =>
                (t ?? '').trim().isEmpty ? 'Escribe el nombre' : null,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _telefono,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            style: letra,
            decoration: const InputDecoration(
              labelText: 'Teléfono (opcional)',
              helperText: 'Sirve para mandarle recordatorios por WhatsApp',
            ),
            validator: (t) =>
                (t ?? '').trim().isEmpty || numeroWhatsApp(t) != null
                ? null
                : 'Revisa el número: deben ser 8 dígitos, o con código de país',
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _notas,
            maxLines: 2,
            textCapitalization: TextCapitalization.sentences,
            style: letra,
            decoration: const InputDecoration(labelText: 'Notas (opcional)'),
          ),
          const SizedBox(height: 18),
          ErrorDeFormulario(_error),
          BotonAccion(texto: 'Guardar', accion: _guardar),
        ],
      ),
    );
  }
}
