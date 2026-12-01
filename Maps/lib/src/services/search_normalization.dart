import 'package:unorm_dart/unorm_dart.dart' as unorm;

final _marks = RegExp(r'\p{M}', unicode: true);
final _separators = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

/// Matches the data builder's Unicode normalization, including Vietnamese Đ.
String normalizePlaceName(String value) => unorm
    .nfkd(value.toLowerCase().replaceAll('đ', 'd'))
    .replaceAll(_marks, '')
    .replaceAll(_separators, ' ')
    .trim()
    .replaceAll(RegExp(r'\s+'), ' ');

String searchPrefix(String query) => String.fromCharCodes(
  normalizePlaceName(query).split(' ').first.runes.take(2),
);
