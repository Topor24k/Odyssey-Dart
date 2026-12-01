import 'dart:async';
import 'package:odyssey_map/config/map_config.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // Real map/ORS calls belong in explicit integration checks, never unit tests.
  // Mock HTTP routing tests opt in through ApiRoutingProvider(enabled: true).
  MapConfig.networkOverride = false;
  await testMain();
}
