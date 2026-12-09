import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

typedef ShareFile = Future<void> Function(Uint8List bytes, String fileName);

const _xlsxMime = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

/// Opens the system share sheet (Android) or downloads the file (web).
final shareFileProvider = Provider<ShareFile>((ref) => (bytes, name) async {
      await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(bytes, mimeType: _xlsxMime, name: name)],
        fileNameOverrides: [name],
      ));
    });
