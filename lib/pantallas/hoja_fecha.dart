import 'package:material_ui/material_ui.dart';

import '../nucleo/formatos.dart';
import '../nucleo/tema.dart';
import '../widgets/comunes.dart';

enum Paso {
  llegada(
    'Llegada',
    hecho: 'Llegó',
    futuro: 'Llega',
    atrasado: 'Se esperaba',
    boton: 'Ya llegó',
    queda: 'queda como llegado.',
    icono: Icons.local_shipping_outlined,
  ),
  entrega(
    'Entrega',
    hecho: 'Entregado',
    futuro: 'Se entrega',
    atrasado: 'Era para el',
    boton: 'Ya lo entregué',
    queda: 'queda como entregado.',
    icono: Icons.shopping_bag_outlined,
  );

  const Paso(
    this.nombre, {
    required this.hecho,
    required this.futuro,
    required this.atrasado,
    required this.boton,
    required this.queda,
    required this.icono,
  });
  final String nombre;
  final String hecho;
  final String futuro;
  final String atrasado;
  final String boton;
  final String queda;
  final IconData icono;

  /// Cómo se lee una fecha prevista según si ya pasó.
  String prevista(DateTime fecha) => fecha.isBefore(hoy()) ? atrasado : futuro;
}

/// Lo que se eligió en [elegirFecha]; `fecha` nula es "quitar la fecha".
typedef FechaElegida = ({DateTime? fecha});

/// Abre el calendario. Devuelve `null` si se cerró sin guardar.
Future<FechaElegida?> elegirFecha(
  BuildContext context, {
  required Paso paso,
  required String titulo,
  DateTime? actual,
  bool esPrevista = false,
  DateTime? desde,
  DateTime? hasta,
}) => abrirHoja<FechaElegida>(
  context,
  _HojaFecha(
    paso: paso,
    titulo: titulo,
    actual: actual,
    esPrevista: esPrevista,
    desde: desde,
    hasta: hasta,
  ),
);

class _HojaFecha extends StatefulWidget {
  const _HojaFecha({
    required this.paso,
    required this.titulo,
    required this.esPrevista,
    this.actual,
    this.desde,
    this.hasta,
  });
  final Paso paso;
  final String titulo;

  /// La fecha que ya tiene, si tiene.
  final DateTime? actual;
  final bool esPrevista;

  /// Una entrega no puede ser antes de la llegada, ni una llegada después de
  /// la entrega.
  final DateTime? desde;
  final DateTime? hasta;

  @override
  State<_HojaFecha> createState() => _HojaFechaState();
}

class _HojaFechaState extends State<_HojaFecha> {
  late final _primera = widget.desde ?? primeraFecha;
  late final _ultima = widget.hasta ?? ultimaFecha();
  late DateTime _fecha = _dentro(
    // Si ya se pasó lo previsto, lo normal es que esté pasando hoy
    widget.esPrevista && widget.actual!.isBefore(hoy())
        ? hoy()
        : widget.actual ?? hoy(),
  );

  DateTime _dentro(DateTime f) => f.isBefore(_primera)
      ? _primera
      : f.isAfter(_ultima)
      ? _ultima
      : f;

  @override
  Widget build(BuildContext context) {
    final futura = _fecha.isAfter(hoy());
    final p = widget.paso;
    return HojaFormulario(
      titulo: widget.titulo,
      children: [
        Card(
          color: Colores.claro,
          child: CalendarDatePicker(
            initialDate: _fecha,
            firstDate: _primera,
            lastDate: _ultima,
            onDateChanged: (f) => setState(() => _fecha = f),
          ),
        ),
        const SizedBox(height: 12),
        Semantics(
          liveRegion: true,
          child: Text(
            futura
                ? '${formatoFecha(_fecha)}: es solo una fecha prevista. Ese día '
                      'toca "${p.boton}".'
                : '${formatoFecha(_fecha)}: ${p.queda}',
            style: const TextStyle(fontSize: 16, color: Colores.apagado),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () => Navigator.pop(context, (fecha: _fecha)),
          child: const Text('Guardar fecha'),
        ),
        if (widget.actual != null)
          TextButton(
            onPressed: () => Navigator.pop(context, (fecha: null)),
            child: const Text('Quitar la fecha'),
          ),
      ],
    );
  }
}
