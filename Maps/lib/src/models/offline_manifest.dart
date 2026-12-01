class OfflineManifest {
  OfflineManifest.fromJson(Map<String, Object?> json)
    : maxZoom = (json['maxZoom'] as num).toInt(),
      searchFormat = (json['searchFormat'] as num?)?.toInt() ?? 1,
      placeCount = (json['placeCount'] as num).toInt(),
      dataBytes = (json['dataBytes'] as num).toInt(),
      version = json['created'] as String,
      chunks = (json['chunks'] as List<Object?>).cast<String>(),
      searchShards = (json['searchShards'] as Map<String, Object?>)
          .cast<String, String>(),
      countries = (json['countries'] as Map<String, Object?>).map(
        (key, value) => MapEntry(key, (value as num).toInt()),
      );

  final int maxZoom;
  final int searchFormat;
  final int placeCount;
  final int dataBytes;
  final String version;
  final List<String> chunks;
  final Map<String, String> searchShards;
  final Map<String, int> countries;
}
