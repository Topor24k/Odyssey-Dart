import 'package:supabase_flutter/supabase_flutter.dart';

/// Uses the host's existing SDK session, without importing or configuring the app.
/// Standalone examples may instead inject ApiRoutingProvider(token: ...).
Future<String?> currentRoutingToken() async {
  try {
    return Supabase.instance.client.auth.currentSession?.accessToken;
  } on Object {
    return null;
  }
}
