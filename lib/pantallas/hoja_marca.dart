import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import 'package:uuid/uuid.dart';

import '../datos/modelos.dart';
import '../datos/proveedores.dart';
import '../widgets/comunes.dart';

class HojaMarca extends ConsumerStatefulWidget {
  const HojaMarca({super.key, this.marca});
  final Marca? marca;

  @override
  ConsumerState<HojaMarca> createState() => _HojaMarcaState();
}

class _HojaMarcaState extends ConsumerState<HojaMarca> {
  final _formulario = GlobalKey<FormState>();
  late final _id = widget.marca?.id ?? const Uuid().v4();
  late final _nombre = TextEditingController(text: widget.marca?.nombre);
  String? _error;

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formulario.currentState!.validate()) return;
    setState(() => _error = null);
    final repo = ref.read(repositorioProvider);
    try {
      if (widget.marca != null || await repo.crearMarca(_id, _nombre.text)) {
        await repo.renombrarMarca(_id, _nombre.text);
      }
      ref.read(versionProvider.notifier).actualizar();
      if (mounted) {
        Navigator.pop(context, Marca(id: _id, nombre: _nombre.text.trim()));
      }
    } on PostgrestException catch (e) {
      if (!mounted) return;
      setState(
        () => _error = e.code == '23505'
            ? 'Ya tienes una marca con ese nombre. Si no la ves, está desactivada: '
                  'actívala en Ajustes > Marcas.'
            : errorAlGuardar(e),
      );
    } catch (e) {
      if (mounted) setState(() => _error = errorAlGuardar(e));
    }
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _formulario,
    child: HojaFormulario(
      titulo: widget.marca == null ? 'Nueva marca' : 'Cambiar nombre',
      children: [
        TextFormField(
          controller: _nombre,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          style: Theme.of(context).textTheme.bodyLarge,
          decoration: const InputDecoration(labelText: 'Nombre de la marca'),
          validator: (t) =>
              (t ?? '').trim().isEmpty ? 'Escribe el nombre' : null,
        ),
        const SizedBox(height: 18),
        ErrorDeFormulario(_error),
        BotonAccion(texto: 'Guardar', accion: _guardar),
      ],
    ),
  );
}
