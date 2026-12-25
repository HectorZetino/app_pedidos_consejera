import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../datos/descargar.dart';
import '../datos/modelos.dart';
import '../datos/proveedores.dart';
import '../nucleo/errores.dart';
import '../nucleo/tema.dart';
import '../widgets/comunes.dart';
import 'hoja_marca.dart';
import 'seccion_respaldo.dart';

class PantallaAjustes extends ConsumerWidget {
  const PantallaAjustes({super.key});

  Future<void> _exportar(BuildContext context, WidgetRef ref) async {
    final mensajero = ScaffoldMessenger.of(context);
    try {
      await entregarArchivos(await ref.read(repositorioProvider).exportar());
    } catch (e) {
      avisarCon(mensajero, 'No se pudo exportar. ${mensajeDeError(e)}');
    }
  }

  Future<void> _salir(BuildContext context, WidgetRef ref) async {
    final si = await confirmar(
      context,
      titulo: '¿Cerrar sesión?',
      texto:
          'Tus datos siguen guardados. Para volver a entrar vas a necesitar '
          'tu correo y contraseña.',
      si: 'Cerrar sesión',
      no: 'Quedarme',
    );
    if (!si) return;
    try {
      await ref.read(sesionProvider).salir();
    } catch (_) {
      // Sin señal igual se cierra en este equipo
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sesion = ref.read(sesionProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: Contenido(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: ListTile(
                minTileHeight: 68,
                leading: const IconoAcento(Icons.sell_outlined),
                title: Text(
                  'Marcas',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                subtitle: const Text(
                  'Agregar, cambiar nombre o desactivar',
                  style: TextStyle(fontSize: 16),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/ajustes/marcas'),
              ),
            ),
            if (ref.watch(respaldoProvider) case final respaldo?) ...[
              const SizedBox(height: 24),
              SeccionRespaldo(respaldo),
            ],
            const SizedBox(height: 24),
            Text('Excel', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            const Text(
              'Saca tus clientas, pedidos y abonos en tres archivos que se '
              'abren en Excel.',
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 12),
            BotonAccion(
              texto: 'Exportar a Excel',
              icono: Icons.table_chart_outlined,
              principal: false,
              accion: () => _exportar(context, ref),
            ),
            if (sesion.conCuenta) ...[
              const SizedBox(height: 32),
              Text(
                'Entraste como ${sesion.correo ?? ''}',
                style: const TextStyle(fontSize: 16, color: Colores.apagado),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => _salir(context, ref),
                icon: const Icon(Icons.logout),
                label: const Text('Cerrar sesión'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class PantallaMarcas extends ConsumerWidget {
  const PantallaMarcas({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(
      title: const Text('Marcas'),
      actions: const [BotonActualizar()],
    ),
    floatingActionButton: FloatingActionButton.extended(
      heroTag: null,
      onPressed: () => abrirHoja<Marca>(context, const HojaMarca()),
      icon: const Icon(Icons.add),
      label: const Text('Nueva marca'),
    ),
    body: VerDatos(
      valor: ref.watch(marcasProvider),
      builder: (marcas) => ListaActualizable(
        espacioAbajo: 96,
        children: [
          if (marcas.isEmpty)
            const ListaVacia(
              icono: Icons.sell_outlined,
              texto: 'Todavía no hay marcas. Agrega las de los catálogos que vendes.',
            ),
          for (final m in marcas)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ListTile(
                  minTileHeight: 64,
                  title: Text(
                    m.nombre,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(color: m.activa ? null : Colores.apagado),
                  ),
                  subtitle: m.activa
                      ? null
                      : const Text(
                          'Desactivada',
                          style: TextStyle(fontSize: 16),
                        ),
                  trailing: Switch(
                    value: m.activa,
                    onChanged: (activa) => hacerCambio(
                      context,
                      ref,
                      () => ref
                          .read(repositorioProvider)
                          .activarMarca(m.id, activa),
                      exito: activa
                          ? '${m.nombre} se puede usar otra vez.'
                          : '${m.nombre} ya no saldrá en pedidos nuevos.',
                    ),
                  ),
                  onTap: () => abrirHoja<Marca>(context, HojaMarca(marca: m)),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
