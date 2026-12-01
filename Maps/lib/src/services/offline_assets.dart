import 'dart:convert';
import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart';
import '../models/offline_manifest.dart';

class OfflineAssets {
  OfflineAssets._(this.bundle, this.prefix, this.manifest);
  final AssetBundle bundle;
  final String prefix;
  final OfflineManifest manifest;

  static Future<OfflineAssets> open({AssetBundle? bundle}) async {
    final source = bundle ?? rootBundle;
    // A package dependency and its standalone example/tests use different roots.
    for (final prefix in [
      'packages/odyssey_map/assets/offline/',
      'assets/offline/',
    ]) {
      try {
        final raw = await source.loadString(
          '${prefix}manifest.json',
          cache: false,
        );
        final manifest = OfflineManifest.fromJson(
          (jsonDecode(raw) as Map<String, Object?>),
        );
        if (manifest.countries.length != 11 || manifest.chunks.isEmpty) {
          throw const FormatException('Incomplete offline pack');
        }
        return OfflineAssets._(source, prefix, manifest);
      } on FlutterError {
        continue;
      }
    }
    throw const FormatException(
      'Offline map assets are missing. Rebuild the app with its map pack.',
    );
  }

  Future<Object?> json(String name) async =>
      jsonDecode(await bundle.loadString('$prefix$name', cache: false));
}
