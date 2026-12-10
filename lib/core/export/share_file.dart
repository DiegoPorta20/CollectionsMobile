import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

const xlsxMimeType = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

/// Writes [bytes] to the app's temporary folder as [fileName] and opens the system share sheet.
/// share_plus exposes the file through its own FileProvider, so no Android configuration is needed.
Future<void> shareGeneratedFile(List<int> bytes, String fileName, {required String mimeType, String? subject}) async {
  final dir = Directory('${(await getTemporaryDirectory()).path}${Platform.pathSeparator}exports');
  await dir.create(recursive: true);
  final file = File('${dir.path}${Platform.pathSeparator}$fileName');
  await file.writeAsBytes(bytes, flush: true);
  await SharePlus.instance.share(ShareParams(
    files: [XFile(file.path, mimeType: mimeType, name: fileName)],
    subject: subject ?? fileName,
  ));
}
