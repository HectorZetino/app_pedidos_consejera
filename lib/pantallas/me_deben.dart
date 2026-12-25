import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../datos/modelos.dart';
import '../datos/proveedores.dart';
import '../datos/whatsapp.dart';
import '../nucleo/formatos.dart';
import '../nucleo/tema.dart';
import '../widgets/comunes.dart';
import 'hoja_abono.dart';
import 'hoja_clienta.dart';

class PantallaMeDeben extends ConsumerWidget {
  const PantallaMeDeben({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(
      title: const Text('Me deben'),
      actions: const [BotonActualizar()],
    ),
    body: VerDatos(
      valor: ref.watch(clientasProvider),
      builder: (todas) {
        final deben = todas.where((c) => c.saldo.saldo > 0).toList()
          ..sort((a, b) => b.saldo.saldo.compareTo(a.saldo.saldo));
        return ListaActualizable(
          children: [
            if (deben.isEmpty)
              const ListaVacia(
                icono: Icons.sentiment_satisfied_alt,
                texto: 'Nadie te debe. Todas están al día.',
              )
            else ...[
              Text(
                '${cuenta(deben.length, 'clienta debe', 'clientas deben')} en total',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              Text(
                formatoQ(deben.fold(0, (s, c) => s + c.saldo.saldo)),
                style: Theme.of(context).textTheme.displaySmall
                    ?.copyWith(color: Colores.debe),
              ),
              const SizedBox(height: 14),
            ],
            for (final c in deben) _Deudora(c),
          ],
        );
      },
    ),
  );
}

class _Deudora extends StatelessWidget {
  const _Deudora(this.clienta);
  final Clienta clienta;

  Future<void> _whatsapp(BuildContext context) async {
    final numero = numeroWhatsApp(clienta.telefono);
    if (numero == null) {
      await abrirHoja<Clienta>(context, HojaClienta(clienta: clienta));
      return;
    }
    final mensajero = ScaffoldMessenger.of(context);
    final texto = recordatorio(
      nombre: clienta.nombre,
      saldo: clienta.saldo.saldo,
      debeEntregado: clienta.saldo.debeEntregado,
    );
    var abrio = false;
    try {
      abrio = await launchUrl(
        enlaceWhatsApp(numero, texto),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      // Se avisa abajo
    }
    if (!abrio) {
      avisarCon(mensajero, 'No se pudo abrir WhatsApp en este equipo.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = clienta;
    final s = c.saldo;
    final sinTelefono = numeroWhatsApp(c.telefono) == null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: InkWell(
          onTap: () => context.push('/clientas/${c.id}'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Inicial(c.nombre),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        c.nombre,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      formatoQ(s.saldo),
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(color: Colores.debe),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'De lo ya entregado: ${formatoQ(s.debeEntregado)}',
                  style: const TextStyle(fontSize: 16),
                ),
                Text(
                  s.ultimoAbono == null
                      ? 'No ha dado abonos'
                      : 'Último abono: ${formatoFecha(s.ultimoAbono!)}',
                  style: const TextStyle(fontSize: 16, color: Colores.apagado),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _whatsapp(context),
                        child: sinTelefono
                            ? const Text(
                                'Agregar teléfono',
                                textAlign: TextAlign.center,
                              )
                            : const FittedBox(child: Text('WhatsApp')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => abrirHoja<bool>(
                          context,
                          HojaAbono(clienteId: c.id, nombre: c.nombre),
                        ),
                        child: const Text('Abono'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
