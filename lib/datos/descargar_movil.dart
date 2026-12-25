import 'package:share_plus/share_plus.dart';

import 'archivo.dart';

Future<bool> entregar(List<Archivo> archivos) async {
  final resultado = await SharePlus.instance.share(
    ShareParams(
      subject: 'Mis pedidos',
      files: [
        for (final a in archivos) XFile.fromData(a.bytes, mimeType: a.tipo),
      ],
      fileNameOverrides: [for (final a in archivos) a.nombre],
    ),
  );
  return resultado.status != ShareResultStatus.dismissed;
}
