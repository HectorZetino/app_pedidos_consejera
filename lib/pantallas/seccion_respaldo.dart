import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../datos/descargar.dart';
import '../datos/local/respaldo.dart';
import '../datos/navegador.dart';
import '../datos/proveedores.dart';
import '../nucleo/errores.dart';
import '../nucleo/formatos.dart';
import '../nucleo/tema.dart';
import '../widgets/comunes.dart';

const _esteEquipo = kIsWeb ? 'este navegador' : 'este teléfono';

class SeccionRespaldo extends ConsumerWidget {
  const SeccionRespaldo(this.respaldo, {super.key});
  final Respaldo respaldo;

  Future<void> _guardar(BuildContext context, WidgetRef ref) async {
    final mensajero = ScaffoldMessenger.of(context);
    final version = ref.read(versionProvider.notifier);
    try {
      final entregado = await entregarArchivos([
        await respaldo.crearRespaldo(),
      ]);
      if (!entregado) return;
      await respaldo.anotarRespaldo();
      version.actualizar();
      avisarCon(
        mensajero,
        kIsWeb
            ? 'Respaldo descargado. Guárdalo en un lugar seguro.'
            : 'Respaldo listo. Revisa que haya llegado a donde lo mandaste.',
      );
    } catch (e) {
      avisarCon(mensajero, 'No se hizo el respaldo. ${mensajeDeError(e)}');
    }
  }

  Future<void> _restaurar(BuildContext context, WidgetRef ref) async {
    final mensajero = ScaffoldMessenger.of(context);
    final version = ref.read(versionProvider.notifier);
    try {
      // Sin filtrar por tipo: WhatsApp y Drive a veces cambian el del archivo
      final archivo = await openFile();
      if (archivo == null) return;
      final String texto;
      try {
        texto = await archivo.readAsString();
      } catch (_) {
        throw const ErrorParaMostrar(
          'No se pudo leer ese archivo. Prueba con otro.',
        );
      }
      final contenido = leerRespaldo(texto);
      final actual = await respaldo.conteo();
      if (!context.mounted) return;
      final si = await confirmar(
        context,
        titulo: '¿Restaurar este respaldo?',
        texto:
            'Es del ${formatoFecha(contenido.creadoEn)} y trae ${contenido.conteo}.\n\n'
            '${actual.vacio ? 'Ahora no hay nada guardado en $_esteEquipo.' : 'En $_esteEquipo hay $actual. Eso se borra y queda solo lo del respaldo.'}',
        si: 'Restaurar',
      );
      if (!si) return;
      await respaldo.restaurar(contenido);
      version.actualizar();
      avisarCon(mensajero, 'Listo: se restauraron ${contenido.conteo}.');
    } catch (e) {
      avisarCon(mensajero, 'No se restauró nada. ${mensajeDeError(e)}');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ultimo = ref.watch(ultimoRespaldoProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Respaldo', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 4),
        const Text(
          'Tus datos están guardados solo en $_esteEquipo. '
          '${kIsWeb ? 'Si borras los datos del navegador, se pierden.' : 'Si lo pierdes o quitas la app, se pierden.'} '
          'Guarda un respaldo cada semana, por ejemplo en Drive.',
          style: TextStyle(fontSize: 16),
        ),
        if (safariPuedeBorrar) const _AvisoSafari(),
        const SizedBox(height: 8),
        if (ultimo.hasValue)
          Text(
            ultimo.value == null
                ? 'Todavía no has hecho ninguno.'
                : 'Último respaldo: ${formatoFecha(ultimo.value!)}',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colores.apagado,
            ),
          ),
        const SizedBox(height: 12),
        BotonAccion(
          texto: 'Guardar respaldo',
          icono: Icons.save_alt,
          accion: () => _guardar(context, ref),
        ),
        const SizedBox(height: 10),
        BotonAccion(
          texto: 'Restaurar un respaldo',
          icono: Icons.settings_backup_restore,
          principal: false,
          accion: () => _restaurar(context, ref),
        ),
      ],
    );
  }
}

class _AvisoSafari extends StatelessWidget {
  const _AvisoSafari();

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF1DC),
      borderRadius: BorderRadius.circular(12),
    ),
    child: const Text(
      'En iPhone, Safari puede borrar los datos si pasas una semana sin abrir '
      'esta página. Para evitarlo, antes de anotar pedidos toca Compartir y '
      'luego "Agregar a inicio", y ábrela siempre desde ese ícono. Si ya tienes '
      'datos aquí, guarda un respaldo y restáuralo allá.',
      style: TextStyle(fontSize: 16),
    ),
  );
}
