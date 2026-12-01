import 'dart:js_interop';
import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart';

@JS('fetch')
external JSPromise<_AssetResponse> _fetch(JSString url);

extension type _AssetResponse(JSObject _) implements JSObject {
  external bool get ok;
  external JSPromise<JSArrayBuffer> arrayBuffer();
}

/// Real bundled files served by tool/serve_test_assets.py; no external service.
class BrowserAssets extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    final path = key.replaceFirst('packages/odyssey_map/', '');
    if (!path.startsWith('assets/')) {
      throw FlutterError('Unexpected test asset');
    }
    final response = await _fetch(
      'http://localhost:52376/${path.substring(7)}'.toJS,
    ).toDart;
    if (!response.ok) throw FlutterError('Test asset unavailable: $path');
    return (await response.arrayBuffer().toDart).toDart.asByteData();
  }
}
