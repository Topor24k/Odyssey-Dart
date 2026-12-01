import 'dart:convert';
import 'package:flutter/material.dart';

/// Renders either an in-memory `data:image/...;base64,...` snapshot (e.g., from
/// the laptop webcam capture) or a standard network image URL.
class GalleryImage extends StatelessWidget {
  const GalleryImage(
    this.url, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.cacheWidth,
    this.fallbackColor,
    this.fallbackSize = 24,
  });

  final String url;
  final double? width, height;
  final BoxFit fit;
  final int? cacheWidth;
  final Color? fallbackColor;
  final double fallbackSize;

  @override
  Widget build(BuildContext context) {
    if (url.startsWith('data:image/')) {
      final comma = url.indexOf(',');
      if (comma > 0) {
        try {
          final bytes = base64Decode(url.substring(comma + 1));
          return Image.memory(
            bytes,
            width: width,
            height: height,
            fit: fit,
            cacheWidth: cacheWidth,
            errorBuilder: (_, _, _) => _fallback(),
          );
        } on Object {
          return _fallback();
        }
      }
    }
    return Image.network(
      url,
      width: width,
      height: height,
      fit: fit,
      cacheWidth: cacheWidth,
      loadingBuilder: (_, child, progress) =>
          progress == null ? child : _fallback(),
      errorBuilder: (_, _, _) => _fallback(),
    );
  }

  Widget _fallback() => SizedBox(
    width: width,
    height: height,
    child: Center(
      child: Icon(
        Icons.photo_outlined,
        color: fallbackColor,
        size: fallbackSize,
      ),
    ),
  );
}
