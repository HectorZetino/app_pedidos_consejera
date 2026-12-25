import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../datos/modelos.dart';
import '../datos/proveedores.dart';
import '../nucleo/errores.dart';
import '../nucleo/formatos.dart';
import '../nucleo/tema.dart';
import '../widgets/comunes.dart';
import 'hoja_abono.dart';
import 'hoja_clienta.dart';
import 'tarjeta_pedido.dart';

class PantallaFichaClienta extends ConsumerWidget {
  const PantallaFichaClienta({super.key, required this.id});
  final String id;

  Future<void> _cambiarActiva(
    BuildContext context,
    WidgetRef ref,
    Clienta c,
  ) async {
    if (c.activa) {
      final si = await confirmar(
        context,
        titulo: '¿Desactivar a ${c.nombre}?',
        texto: c.saldo.saldo > 0
            ? 'Todavía debe ${formatoQ(c.saldo.saldo)}. Ya no saldrá en la lista de '
                  'clientas, pero seguirá en "Me deben" hasta que pague.'
            : 'Ya no saldrá en la lista de clientas. Su historial se conserva y '
                  'puedes activarla otra vez.',
        si: 'Desactivar',
      );
      if (!si || !context.mounted) return;
    }
    await hacerCambio(
      context,
      ref,
      () => ref.read(repositorioProvider).activarClienta(c.id, !c.activa),
      exito: c.activa
          ? '${c.nombre} quedó desactivada.'
          : '${c.nombre} está activa otra vez.',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final valor = ref
        .watch(clientasProvider)
        .whenData((l) => l.where((c) => c.id == id).firstOrNull);
    final clienta = valor.value;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Clienta'),
        actions: [
          const BotonActualizar(),
          if (clienta != null)
            PopupMenuButton<VoidCallback>(
              tooltip: 'Más opciones',
              onSelected: (accion) => accion(),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: () => abrirHoja<Clienta>(
                    context,
                    HojaClienta(clienta: clienta),
                  ),
                  child: const Text('Editar'),
                ),
                PopupMenuItem(
                  value: () => _cambiarActiva(context, ref, clienta),
                  child: Text(
                    clienta.activa ? 'Desactivar' : 'Activar otra vez',
                  ),
                ),
              ],
            ),
        ],
      ),
      body: VerDatos(
        valor: valor,
        builder: (c) => c == null
            ? const ListaVacia(
                icono: Icons.person_off_outlined,
                texto: 'Esta clienta no existe.',
              )
            : _Ficha(c),
      ),
    );
  }
}

class _Ficha extends ConsumerWidget {
  const _Ficha(this.clienta);
  final Clienta clienta;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = clienta;
    final s = c.saldo;
    final (titulo, color) = switch (s.saldo) {
      > 0 => ('Debe', Colores.debe),
      < 0 => ('Saldo a favor', Colores.aFavor),
      _ => ('Al día, no debe nada', Colores.aFavor),
    };
    final pedidos = ref
        .watch(pedidosProvider)
        .whenData((l) => l.where((p) => p.clienteId == c.id).toList());
    final anulados = ref.watch(pedidosAnuladosProvider(c.id)).value ?? const [];

    return ListaActualizable(
      children: [
        Text(c.nombre, style: Theme.of(context).textTheme.headlineMedium),
        if ((c.telefono ?? '').isNotEmpty)
          Text(c.telefono!, style: Theme.of(context).textTheme.bodyLarge),
        if ((c.notas ?? '').isNotEmpty)
          Text(
            c.notas!,
            style: const TextStyle(fontSize: 16, color: Colores.apagado),
          ),
        if (!c.activa)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Etiqueta('Desactivada', color: Colores.apagado),
            ),
          ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(titulo, style: Theme.of(context).textTheme.bodyLarge),
                Text(
                  formatoQ(s.saldo.abs()),
                  style: Theme.of(context).textTheme.displaySmall
                      ?.copyWith(color: color),
                ),
                if (s.debeEntregado > 0)
                  Text(
                    'De lo ya entregado: ${formatoQ(s.debeEntregado)}',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: () => abrirHoja<bool>(
                    context,
                    HojaAbono(clienteId: c.id, nombre: c.nombre),
                  ),
                  icon: const Icon(Icons.payments_outlined),
                  label: const Text('Registrar abono'),
                ),
                if (c.activa) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () =>
                        context.push('/pedidos/nuevo?clienta=${c.id}'),
                    icon: const Icon(Icons.add),
                    label: const Text('Nuevo pedido'),
                  ),
                ],
              ],
            ),
          ),
        ),
        const TituloSeccion('Pedidos'),
        _Parte(
          valor: pedidos,
          vacia: 'No tiene pedidos.',
          builder: (p) => TarjetaPedido(p, conNombre: false),
        ),
        for (final p in anulados)
          ListTile(
            dense: true,
            title: Text(
              'Pedido del ${formatoFecha(p.fecha)}, anulado',
              style: const TextStyle(fontSize: 16, color: Colores.apagado),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/pedidos/${p.id}'),
          ),
        const TituloSeccion('Abonos'),
        _Parte(
          valor: ref.watch(abonosProvider(c.id)),
          vacia: 'No tiene abonos.',
          builder: (a) => _FilaAbono(a, clienta: c.nombre),
        ),
      ],
    );
  }
}

/// Una lista dentro de la ficha, con su propia espera y su propio error.
class _Parte<T> extends StatelessWidget {
  const _Parte({
    required this.valor,
    required this.vacia,
    required this.builder,
  });
  final AsyncValue<List<T>> valor;
  final String vacia;
  final Widget Function(T) builder;

  @override
  Widget build(BuildContext context) {
    if (valor.hasError && !valor.isLoading) {
      return ErrorDeFormulario(mensajeDeError(valor.error!));
    }
    final lista = valor.value;
    if (lista == null) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (lista.isEmpty) {
      return Text(
        vacia,
        style: const TextStyle(fontSize: 16, color: Colores.apagado),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [for (final x in lista) builder(x)],
    );
  }
}

class _FilaAbono extends ConsumerWidget {
  const _FilaAbono(this.abono, {required this.clienta});
  final Abono abono;
  final String clienta;

  Future<void> _anular(BuildContext context, WidgetRef ref) async {
    final si = await confirmar(
      context,
      titulo: '¿Anular este abono?',
      texto:
          'La deuda de $clienta subirá ${formatoQ(abono.monto)}. '
          'El abono queda en el historial como anulado.',
      si: 'Sí, anular',
    );
    if (!si || !context.mounted) return;
    await hacerCambio(
      context,
      ref,
      () => ref.read(repositorioProvider).anularAbono(abono.id),
      exito: 'Abono anulado.',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = abono;
    final notas = a.notas == null ? '' : '  ·  ${a.notas}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: ListTile(
          contentPadding: const EdgeInsets.only(left: 14, right: 4),
          title: Text(
            formatoQ(a.monto),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              decoration: a.anulado ? TextDecoration.lineThrough : null,
              color: a.anulado ? Colores.apagado : null,
            ),
          ),
          subtitle: Text(
            '${formatoFecha(a.fecha)}${a.anulado ? '  ·  Anulado' : ''}$notas',
            style: const TextStyle(fontSize: 16),
          ),
          trailing: a.anulado
              ? null
              : TextButton(
                  onPressed: () => _anular(context, ref),
                  child: const Text('Anular'),
                ),
        ),
      ),
    );
  }
}
