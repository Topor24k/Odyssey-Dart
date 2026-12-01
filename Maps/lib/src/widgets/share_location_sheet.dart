import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import '../gallery/gallery_photo.dart';
import '../services/social_map_state.dart';

/// Opens a share sheet with a copyable Odyssey map link and QR code, applying
/// the active ~1 km privacy blur when enabled.
Future<void> showShareLocationSheet(
  BuildContext context, {
  required LatLng point,
  String? label,
  SocialMapState? social,
}) {
  final state = social ?? SocialMapState.shared;
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => ListenableBuilder(
      listenable: state,
      builder: (ctx, _) {
        final theme = Theme.of(ctx);
        final cs = theme.colorScheme;
        final safe = blurLocation(point, state.privacy);
        final url = state.shareLocationUrl(point, label: label);
        final qrUrl = Uri.https('odyssey.app', '/map', {
          'lat': safe.latitude.toStringAsFixed(4),
          'lng': safe.longitude.toStringAsFixed(4),
        }).toString();

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Share Location Link & QR',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                state.privacyBlurEnabled
                    ? 'Privacy blur (~1 km) is ON — coordinates are snapped to protect homes and lodging.'
                    : 'Exact coordinates are being shared.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              Center(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: cs.outlineVariant),
                  ),
                  child: SizedBox(
                    width: 176,
                    height: 176,
                    child: CustomPaint(painter: _QrCodePainter(qrUrl)),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Privacy blur (~1 km)'),
                subtitle: Text(
                  '${safe.latitude.toStringAsFixed(4)}, ${safe.longitude.toStringAsFixed(4)}',
                ),
                value: state.privacyBlurEnabled,
                onChanged: state.setPrivacyBlur,
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: cs.outlineVariant),
                ),
                child: SelectableText(
                  url,
                  style: theme.textTheme.bodySmall,
                  maxLines: 2,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                icon: const Icon(Icons.copy_rounded),
                label: const Text('Copy share link'),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: url));
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(content: Text('Location link copied')),
                    );
                  }
                },
              ),
            ],
          ),
        );
      },
    ),
  );
}

/// Pure-Dart QR Version 4-L (33×33, up to 78 UTF-8 bytes) encoder & painter.
class _QrCodePainter extends CustomPainter {
  _QrCodePainter(String data) : _matrix = _encodeQrV4L(data);
  final List<List<bool>> _matrix;

  @override
  void paint(Canvas canvas, Size size) {
    final n = _matrix.length;
    final cell = size.width / n;
    final paint = Paint()..color = const Color(0xFF0E0F0C);
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        if (_matrix[r][c]) {
          canvas.drawRect(
            Rect.fromLTWH(c * cell, r * cell, cell + 0.3, cell + 0.3),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrCodePainter old) => false;
}

List<List<bool>> _encodeQrV4L(String text) {
  const n = 33; // Version 4
  const dataCodewords = 80; // 4-L: 80 data + 20 EC = 100 total
  const ecCodewords = 20;

  final rawBytes = utf8.encode(text).take(78).toList();
  final bits = <int>[];
  void pushBits(int val, int len) {
    for (var i = len - 1; i >= 0; i--) {
      bits.add((val >> i) & 1);
    }
  }

  pushBits(0x4, 4); // Byte mode
  pushBits(rawBytes.length, 8);
  for (final b in rawBytes) {
    pushBits(b, 8);
  }
  final maxBits = dataCodewords * 8;
  for (var i = 0; i < 4 && bits.length < maxBits; i++) {
    bits.add(0);
  }
  while (bits.length % 8 != 0) {
    bits.add(0);
  }
  final data = <int>[];
  for (var i = 0; i < bits.length; i += 8) {
    var byte = 0;
    for (var j = 0; j < 8; j++) {
      byte = (byte << 1) | bits[i + j];
    }
    data.add(byte);
  }
  var padToggle = true;
  while (data.length < dataCodewords) {
    data.add(padToggle ? 0xEC : 0x11);
    padToggle = !padToggle;
  }

  // GF(256) with primitive poly 0x11D
  final exp = List<int>.filled(512, 0);
  final log = List<int>.filled(256, 0);
  var x = 1;
  for (var i = 0; i < 255; i++) {
    exp[i] = x;
    log[x] = i;
    x <<= 1;
    if ((x & 0x100) != 0) x ^= 0x11D;
  }
  for (var i = 255; i < 512; i++) {
    exp[i] = exp[i - 255];
  }
  int mul(int a, int b) => (a == 0 || b == 0) ? 0 : exp[log[a] + log[b]];

  var gen = <int>[1];
  for (var i = 0; i < ecCodewords; i++) {
    final next = List<int>.filled(gen.length + 1, 0);
    for (var j = 0; j < gen.length; j++) {
      next[j] ^= gen[j];
      next[j + 1] ^= mul(gen[j], exp[i]);
    }
    gen = next;
  }
  final rem = List<int>.filled(ecCodewords, 0);
  for (final b in data) {
    final factor = b ^ rem[0];
    for (var i = 0; i < ecCodewords - 1; i++) {
      rem[i] = rem[i + 1] ^ mul(gen[i + 1], factor);
    }
    rem[ecCodewords - 1] = mul(gen[ecCodewords], factor);
  }

  final codewords = [...data, ...rem];
  final mod = List.generate(n, (_) => List<bool>.filled(n, false));
  final fn = List.generate(n, (_) => List<bool>.filled(n, false));

  void setFn(int r, int c, bool v) {
    if (r < 0 || r >= n || c < 0 || c >= n) return;
    mod[r][c] = v;
    fn[r][c] = true;
  }

  void finder(int r0, int c0) {
    for (var dr = -1; dr <= 7; dr++) {
      for (var dc = -1; dc <= 7; dc++) {
        final inBox = dr >= 0 && dr <= 6 && dc >= 0 && dc <= 6;
        final dark =
            inBox &&
            (dr == 0 ||
                dr == 6 ||
                dc == 0 ||
                dc == 6 ||
                (dr >= 2 && dr <= 4 && dc >= 2 && dc <= 4));
        setFn(r0 + dr, c0 + dc, dark);
      }
    }
  }

  finder(0, 0);
  finder(0, n - 7);
  finder(n - 7, 0);

  // Alignment pattern at (26, 26) for Version 4
  for (var dr = -2; dr <= 2; dr++) {
    for (var dc = -2; dc <= 2; dc++) {
      final dark =
          dr.abs() == 2 || dc.abs() == 2 || (dr == 0 && dc == 0);
      setFn(26 + dr, 26 + dc, dark);
    }
  }

  // Timing patterns
  for (var i = 8; i < n - 8; i++) {
    setFn(6, i, i.isEven);
    setFn(i, 6, i.isEven);
  }
  setFn(n - 8, 8, true); // Dark module

  // Reserve format info (EC L = 01, mask 0 = 000 -> format bits 111011111000100)
  const fmt = 0x77C4;
  for (var i = 0; i < 6; i++) {
    setFn(8, i, ((fmt >> (14 - i)) & 1) == 1);
    setFn(n - 1 - i, 8, ((fmt >> i) & 1) == 1);
  }
  setFn(8, 7, ((fmt >> 8) & 1) == 1);
  setFn(8, 8, ((fmt >> 7) & 1) == 1);
  setFn(7, 8, ((fmt >> 6) & 1) == 1);
  for (var i = 0; i < 6; i++) {
    setFn(5 - i, 8, ((fmt >> (5 - i)) & 1) == 1);
  }
  for (var i = 0; i < 8; i++) {
    setFn(8, n - 8 + i, ((fmt >> (7 - i)) & 1) == 1);
  }

  // Place data bits (mask 0: (r + c) % 2 == 0)
  var bitIdx = 0;
  var up = true;
  for (var col = n - 1; col > 0; col -= 2) {
    if (col == 6) col--;
    for (var i = 0; i < n; i++) {
      final r = up ? n - 1 - i : i;
      for (var dx = 0; dx < 2; dx++) {
        final c = col - dx;
        if (fn[r][c]) continue;
        var v = false;
        if (bitIdx < codewords.length * 8) {
          v = ((codewords[bitIdx >> 3] >> (7 - (bitIdx & 7))) & 1) == 1;
          bitIdx++;
        }
        if ((r + c).isEven) v = !v;
        mod[r][c] = v;
      }
    }
    up = !up;
  }
  return mod;
}
