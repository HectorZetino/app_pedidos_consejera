import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../datos/proveedores.dart';
import '../nucleo/errores.dart';
import '../nucleo/formatos.dart';
import '../nucleo/tema.dart';

const anchoMaximo = 760.0;

/// Centra el contenido y evita líneas larguísimas en la computadora.
class Contenido extends StatelessWidget {
  const Contenido({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: anchoMaximo),
      child: child,
    ),
  );
}

/// Contenido centrado con margen, para lo que va fijo arriba de una lista.
class FijoArriba extends StatelessWidget {
  const FijoArriba({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: anchoMaximo),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: child,
      ),
    ),
  );
}

/// Lista que se puede jalar hacia abajo para actualizar.
class ListaActualizable extends ConsumerWidget {
  const ListaActualizable({
    super.key,
    required this.children,
    this.espacioAbajo = 24,
  });
  final List<Widget> children;
  final double espacioAbajo;

  @override
  Widget build(BuildContext context, WidgetRef ref) => RefreshIndicator(
    onRefresh: () async {
      ref.read(versionProvider.notifier).actualizar();
      await Future<void>.delayed(const Duration(milliseconds: 600));
    },
    child: Contenido(
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(16, 8, 16, espacioAbajo),
        children: children,
      ),
    ),
  );
}

class BotonActualizar extends ConsumerWidget {
  const BotonActualizar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Con los datos en el equipo no hay nada que traer de otro lado
    if (!ref.watch(sesionProvider).conCuenta) return const SizedBox.shrink();
    return IconButton(
      tooltip: 'Actualizar',
      icon: const Icon(Icons.refresh),
      onPressed: () => ref.read(versionProvider.notifier).actualizar(),
    );
  }
}

/// Muestra datos, espera o error. Si ya había datos y falló al actualizar,
/// los deja a la vista pero avisa que pueden estar atrasados.
class VerDatos<T> extends ConsumerWidget {
  const VerDatos({super.key, required this.valor, required this.builder});
  final AsyncValue<T> valor;
  final Widget Function(T datos) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void reintentar() => ref.read(versionProvider.notifier).actualizar();

    if (valor.hasValue) {
      final contenido = builder(valor.requireValue);
      if (!valor.hasError || valor.isLoading) return contenido;
      return Column(
        children: [
          MaterialBanner(
            backgroundColor: Colores.aviso,
            leading: const Icon(Icons.cloud_off, color: Colores.porEntregar),
            content: Text(
              'No se pudo actualizar; esto es lo último que se cargó. '
              '${mensajeDeError(valor.error!)}',
            ),
            actions: [
              TextButton(
                onPressed: reintentar,
                child: const Text('Reintentar'),
              ),
            ],
          ),
          Expanded(child: contenido),
        ],
      );
    }
    if (valor.hasError && !valor.isLoading) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, size: 48, color: Colores.apagado),
              const SizedBox(height: 12),
              Text(
                mensajeDeError(valor.error!),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: reintentar,
                child: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }
    return const Center(child: CircularProgressIndicator());
  }
}

class ListaVacia extends StatelessWidget {
  const ListaVacia({super.key, required this.icono, required this.texto});
  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
    child: Column(
      children: [
        IconoAcento(icono, tamano: 44),
        const SizedBox(height: 12),
        Text(
          texto,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyLarge
              ?.copyWith(color: Colores.apagado),
        ),
      ],
    ),
  );
}

void avisar(BuildContext context, String texto) =>
    avisarCon(ScaffoldMessenger.of(context), texto);

void avisarCon(ScaffoldMessengerState mensajero, String texto) => mensajero
  ..hideCurrentSnackBar()
  ..showSnackBar(
    SnackBar(content: Text(texto), duration: const Duration(seconds: 5)),
  );

const yaEstabaGuardado =
    'Ya se había guardado en el intento anterior. Revisa que esté bien.';

/// Hace un cambio, actualiza las listas y avisa. Devuelve si se pudo.
Future<bool> hacerCambio(
  BuildContext context,
  WidgetRef ref,
  Future<void> Function() cambio, {
  String? exito,
}) async {
  final mensajero = ScaffoldMessenger.of(context);
  final version = ref.read(versionProvider.notifier);
  try {
    await cambio();
    version.actualizar();
    if (exito != null) avisarCon(mensajero, exito);
    return true;
  } catch (e) {
    // Pudo haberse guardado aunque no llegara la respuesta: se vuelve a leer
    if (esFalloDeConexion(e)) version.actualizar();
    avisarCon(mensajero, 'No se guardó. ${mensajeDeError(e)}');
    return false;
  }
}

Future<bool> confirmar(
  BuildContext context, {
  required String titulo,
  required String texto,
  required String si,
  String no = 'No, dejarlo así',
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(titulo),
        content: Text(texto, style: Theme.of(context).textTheme.bodyLarge),
        actionsOverflowButtonSpacing: 4,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(no),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(si),
          ),
        ],
      ),
    ) ??
    false;

/// Botón que se bloquea mientras trabaja, para que un doble toque no repita.
class BotonAccion extends StatefulWidget {
  const BotonAccion({
    super.key,
    required this.texto,
    required this.accion,
    this.icono,
    this.principal = true,
  });
  final String texto;
  final IconData? icono;
  final bool principal;
  final Future<void> Function()? accion;

  @override
  State<BotonAccion> createState() => _BotonAccionState();
}

class _BotonAccionState extends State<BotonAccion> {
  bool _trabajando = false;

  Future<void> _tocar() async {
    setState(() => _trabajando = true);
    try {
      await widget.accion!();
    } finally {
      if (mounted) setState(() => _trabajando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final alTocar = _trabajando || widget.accion == null ? null : _tocar;
    final icono = _trabajando
        ? const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          )
        : widget.icono == null
        ? null
        : Icon(widget.icono);
    final texto = Text(widget.texto, textAlign: TextAlign.center);
    return widget.principal
        ? FilledButton.icon(onPressed: alTocar, icon: icono, label: texto)
        : OutlinedButton.icon(onPressed: alTocar, icon: icono, label: texto);
  }
}

/// Recuadro rojo para el error de un formulario; lo escrito se queda.
class ErrorDeFormulario extends StatelessWidget {
  const ErrorDeFormulario(this.mensaje, {super.key});
  final String? mensaje;

  @override
  Widget build(BuildContext context) {
    if (mensaje == null) return const SizedBox.shrink();
    return Semantics(
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colores.error,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.error_outline, color: Colores.debe),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                mensaje!,
                style: const TextStyle(fontSize: 16, color: Colores.debe),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String errorAlGuardar(Object e) =>
    'No se guardó. ${mensajeDeError(e)} Lo que escribiste sigue aquí.';

final primeraFecha = DateTime(2020);

/// Hasta un año adelante alcanza para una llegada o una entrega.
DateTime ultimaFecha() {
  final h = hoy();
  return DateTime(h.year + 1, h.month, h.day);
}

class CampoFecha extends StatelessWidget {
  const CampoFecha({
    super.key,
    required this.etiqueta,
    required this.fecha,
    required this.alCambiar,
    this.sePuedeQuitar = false,
    this.conFuturo = false,
    this.error,
  });
  final String etiqueta;
  final DateTime? fecha;
  final ValueChanged<DateTime?> alCambiar;
  final bool sePuedeQuitar;

  /// Para fechas que todavía no pasan, como la de entrega.
  final bool conFuturo;
  final String? error;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(16),
    onTap: () async {
      final elegida = await showDatePicker(
        context: context,
        initialDate: fecha ?? hoy(),
        firstDate: primeraFecha,
        lastDate: conFuturo ? ultimaFecha() : hoy(),
        helpText: etiqueta,
        confirmText: 'Aceptar',
      );
      if (elegida != null) alCambiar(elegida);
    },
    child: InputDecorator(
      isEmpty: fecha == null,
      decoration: InputDecoration(
        labelText: etiqueta,
        errorText: error,
        suffixIcon: sePuedeQuitar && fecha != null
            ? IconButton(
                tooltip: 'Quitar fecha',
                icon: const Icon(Icons.close),
                onPressed: () => alCambiar(null),
              )
            : const Icon(Icons.calendar_today),
      ),
      child: Text(
        fecha == null ? '' : formatoFecha(fecha!),
        style: Theme.of(context).textTheme.bodyLarge,
      ),
    ),
  );
}

class CampoMonto extends StatelessWidget {
  const CampoMonto({
    super.key,
    required this.controlador,
    required this.etiqueta,
    this.permitirCero = false,
    this.alCambiar,
    this.autofocus = false,
  });
  final TextEditingController controlador;
  final String etiqueta;
  final bool permitirCero;
  final bool autofocus;
  final ValueChanged<String>? alCambiar;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controlador,
    autofocus: autofocus,
    onChanged: alCambiar,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.,]'))],
    style: Theme.of(context).textTheme.bodyLarge,
    decoration: InputDecoration(labelText: etiqueta, prefixText: 'Q '),
    validator: (t) {
      if ((t ?? '').trim().isEmpty) return 'Escribe el monto';
      final m = leerMonto(t!);
      if (m == null) return 'No se entiende el monto. Ejemplo: 125.50';
      if (m == 0 && !permitirCero) return 'El monto debe ser mayor que cero';
      return null;
    },
  );
}

class CampoBuscar extends StatelessWidget {
  const CampoBuscar({
    super.key,
    required this.pista,
    required this.alCambiar,
    this.autofocus = false,
  });
  final String pista;
  final ValueChanged<String> alCambiar;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => TextField(
    autofocus: autofocus,
    onChanged: alCambiar,
    style: Theme.of(context).textTheme.bodyLarge,
    decoration: InputDecoration(
      hintText: pista,
      prefixIcon: const Icon(Icons.search),
    ),
  );
}

/// Etiqueta corta de estado: siempre lleva texto, no solo color.
class Etiqueta extends StatelessWidget {
  const Etiqueta(this.texto, {super.key, required this.color, this.icono});
  final String texto;
  final Color color;
  final IconData? icono;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
    decoration: BoxDecoration(
      color: Colores.claro,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icono != null) ...[
          Icon(icono, size: 16, color: color),
          const SizedBox(width: 5),
        ],
        Flexible(
          child: Text(
            texto,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ),
      ],
    ),
  );
}

/// El logo con el nombre de la app.
class Logo extends StatelessWidget {
  const Logo({super.key, required this.alto});
  final double alto;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/marca/logo.png',
    height: alto,
    filterQuality: FilterQuality.medium,
    semanticLabel: 'PediDelita',
  );
}

/// Ícono de línea con un toque amarillo detrás.
class IconoAcento extends StatelessWidget {
  const IconoAcento(this.icono, {super.key, this.tamano = 28});
  final IconData icono;
  final double tamano;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: tamano * 1.15,
    child: Stack(
      children: [
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            width: tamano * 0.62,
            height: tamano * 0.62,
            decoration: const BoxDecoration(
              color: Colores.acento,
              shape: BoxShape.circle,
            ),
          ),
        ),
        Icon(icono, size: tamano, color: Colores.tinta),
      ],
    ),
  );
}

/// Círculo con la inicial de la clienta.
class Inicial extends StatelessWidget {
  const Inicial(this.nombre, {super.key});
  final String nombre;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CircleAvatar(
      radius: 21,
      backgroundColor: Colores.tinta,
      child: Text(
        nombre.trim().isEmpty
            ? '?'
            : nombre.trim().characters.first.toUpperCase(),
        textScaler: TextScaler.noScaling,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
    ),
  );
}

/// Cuánto se ha pagado del total. El monto siempre va escrito al lado.
class BarraPagado extends StatelessWidget {
  const BarraPagado({super.key, required this.pagado, required this.total});
  final int pagado;
  final int total;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: Container(
        height: 7,
        color: Colores.linea,
        alignment: AlignmentDirectional.centerStart,
        child: FractionallySizedBox(
          widthFactor: total == 0 ? 0 : (pagado / total).clamp(0, 1),
          heightFactor: 1,
          child: const DecoratedBox(
            decoration: BoxDecoration(
              color: Colores.acento,
              borderRadius: BorderRadius.all(Radius.circular(4)),
            ),
          ),
        ),
      ),
    ),
  );
}

/// "Debe Q50.00", "A favor Q20.00" o "Al día"
class TextoSaldo extends StatelessWidget {
  const TextoSaldo(this.saldo, {super.key});
  final int saldo;

  @override
  Widget build(BuildContext context) {
    final (texto, color) = switch (saldo) {
      > 0 => ('Debe ${formatoQ(saldo)}', Colores.debe),
      < 0 => ('A favor ${formatoQ(-saldo)}', Colores.aFavor),
      _ => ('Al día', Colores.apagado),
    };
    return Text(
      texto,
      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: color),
    );
  }
}

class TituloSeccion extends StatelessWidget {
  const TituloSeccion(this.texto, {super.key, this.accion});
  final String texto;
  final Widget? accion;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 8),
    child: Row(
      children: [
        Expanded(
          child: Text(texto, style: Theme.of(context).textTheme.titleLarge),
        ),
        ?accion,
      ],
    ),
  );
}

/// Marco de los formularios que suben desde abajo.
class HojaFormulario extends StatelessWidget {
  const HojaFormulario({
    super.key,
    required this.titulo,
    required this.children,
  });
  final String titulo;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    titulo,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Cerrar',
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.maybePop(context),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    ),
  );
}

/// No se cierra al tocar afuera ni al deslizar: así no se pierde lo escrito.
Future<T?> abrirHoja<T>(BuildContext context, Widget hoja) =>
    showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      showDragHandle: false,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) =>
          Padding(padding: const EdgeInsets.only(top: 16), child: hoja),
    );
