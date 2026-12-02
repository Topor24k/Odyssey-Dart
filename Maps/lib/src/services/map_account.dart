import 'journey_trail.dart';
import 'map_cloud.dart';
import 'pin_repository.dart';
import 'social_map_state.dart';

/// Switches the map's saved data between accounts.
///
/// The host app calls [signIn] once someone is signed in, and [signOut]
/// before they sign out, so one person's pins, photos and trail never show
/// for the next person on the same phone.
abstract final class MapAccount {
  /// Uses [cloud] for the signed-in account and loads its map data. Data
  /// saved on this device before (e.g. offline) is merged in.
  static Future<void> signIn(MapCloud cloud) async {
    MapCloud.current = cloud;
    await Future.wait([
      SocialMapState.shared.load(),
      JourneyTrailController.shared.load(),
    ]);
  }

  /// Sends anything still waiting (up to [wait]; skipped when [send] is
  /// false, e.g. after deleting the account), then forgets this account's
  /// map data on this device.
  static Future<void> signOut({
    bool send = true,
    Duration wait = const Duration(seconds: 5),
  }) async {
    if (send && MapCloud.current != null) {
      try {
        await Future.wait([
          SyncedPinRepository().flush(),
          SocialMapState.shared.flush(),
          JourneyTrailController.shared.flush(),
        ]).timeout(wait);
      } on Object {
        /* Signing out goes ahead; nothing more can be sent. */
      }
    }
    MapCloud.current = null;
    await Future.wait([
      SyncedPinRepository.forget(),
      SocialMapState.shared.forget(),
      JourneyTrailController.shared.forget(),
    ]);
  }
}
