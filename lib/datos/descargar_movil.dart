import 'package:share_plus/share_plus.dart';

import 'csv.dart';

Future<void> entregar(List<ArchivoCsv> archivos) => SharePlus.instance.share(
  ShareParams(
    subject: 'Respaldo de Mis pedidos',
    files: [
      for (final a in archivos) XFile.fromData(a.bytes, mimeType: 'text/csv'),
    ],
    fileNameOverrides: [for (final a in archivos) a.nombre],
  ),
);
