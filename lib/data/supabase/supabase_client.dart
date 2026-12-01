import 'package:supabase_flutter/supabase_flutter.dart';

/// Safe accessor for the Supabase client.
///
/// Returns `null` when Supabase was not initialised (no credentials compiled
/// in). Every future service that talks to Supabase must import this file and
/// guard on `null` — never import [Supabase.instance.client] directly.
///
/// Usage:
/// ```dart
/// final client = supabaseClient;
/// if (client == null) return; // offline / not signed in
/// final rows = await client.from('watchlist_entries').select();
/// ```
SupabaseClient? get supabaseClient {
  try {
    return Supabase.instance.client;
  } catch (_) {
    // Supabase.initialize() was not called (tests, local dev without creds).
    // The SDK reports this with an Error whose type depends on the build mode.
    return null;
  }
}
