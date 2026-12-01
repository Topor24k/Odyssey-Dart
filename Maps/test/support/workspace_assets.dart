import 'dart:io';
import 'package:flutter/services.dart';

class WorkspaceAssets extends CachingAssetBundle {
  final reads = <String>[];
  final root = Directory('assets/offline').existsSync()
      ? Directory.current.path
      : Directory('Maps').absolute.path;

  @override
  Future<ByteData> load(String key) async {
    reads.add(key);
    final path = key.replaceFirst('packages/odyssey_map/', '');
    if ((!path.startsWith('assets/offline/') &&
            !path.startsWith('assets/atlas/')) ||
        path.contains('..')) {
      throw StateError('Unexpected asset path');
    }
    final bytes = await File('$root/$path').readAsBytes();
    return ByteData.sublistView(bytes);
  }
}

class NoNetwork extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      throw StateError('Offline tests must not use HTTP');
}
