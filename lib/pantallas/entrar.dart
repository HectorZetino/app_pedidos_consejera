import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../datos/proveedores.dart';
import '../nucleo/errores.dart';
import '../nucleo/tema.dart';
import '../widgets/comunes.dart';

class PantallaEntrar extends ConsumerStatefulWidget {
  const PantallaEntrar({super.key});

  @override
  ConsumerState<PantallaEntrar> createState() => _PantallaEntrarState();
}

class _PantallaEntrarState extends ConsumerState<PantallaEntrar> {
  final _formulario = GlobalKey<FormState>();
  final _correo = TextEditingController();
  final _contrasena = TextEditingController();
  bool _ver = false;
  bool _entrando = false;
  String? _error;

  @override
  void dispose() {
    _correo.dispose();
    _contrasena.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    if (_entrando || !_formulario.currentState!.validate()) return;
    setState(() {
      _entrando = true;
      _error = null;
    });
    try {
      await ref
          .read(sesionProvider)
          .entrar(_correo.text.trim(), _contrasena.text);
      TextInput.finishAutofillContext();
      // El router pasa solo a Inicio cuando la sesión queda abierta
    } catch (e) {
      if (mounted) setState(() => _error = mensajeDeError(e));
    } finally {
      if (mounted) setState(() => _entrando = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Form(
              key: _formulario,
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(
                      Icons.menu_book_rounded,
                      size: 64,
                      color: Colores.marca,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Mis pedidos',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.displaySmall,
                    ),
                    const SizedBox(height: 28),
                    TextFormField(
                      controller: _correo,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      autofillHints: const [AutofillHints.username],
                      textInputAction: TextInputAction.next,
                      style: Theme.of(context).textTheme.bodyLarge,
                      decoration: const InputDecoration(labelText: 'Correo'),
                      validator: (t) =>
                          (t ?? '').contains('@') ? null : 'Escribe tu correo',
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _contrasena,
                      obscureText: !_ver,
                      autofillHints: const [AutofillHints.password],
                      onFieldSubmitted: (_) => _entrar(),
                      style: Theme.of(context).textTheme.bodyLarge,
                      decoration: InputDecoration(
                        labelText: 'Contraseña',
                        suffixIcon: IconButton(
                          tooltip: _ver
                              ? 'Ocultar contraseña'
                              : 'Ver contraseña',
                          icon: Icon(
                            _ver ? Icons.visibility_off : Icons.visibility,
                          ),
                          onPressed: () => setState(() => _ver = !_ver),
                        ),
                      ),
                      validator: (t) =>
                          (t ?? '').isEmpty ? 'Escribe tu contraseña' : null,
                    ),
                    const SizedBox(height: 18),
                    ErrorDeFormulario(_error),
                    FilledButton(
                      onPressed: _entrando ? null : _entrar,
                      child: Text(_entrando ? 'Entrando…' : 'Entrar'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
