import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth/auth_gate.dart';
import 'auth/auth_service.dart';
import 'data/anime_repository.dart';
import 'data/create_repository.dart';
import 'data/supabase/supabase_config.dart';
import 'data/supabase/watchlist_service.dart';
import 'theme.dart';

/// Supabase credentials are supplied at build time:
///
///   flutter run --dart-define-from-file=dart_defines/local.json
///
/// The app starts normally without them (Supabase features are simply inactive).
/// Never pass credentials as plain --dart-define on a shared terminal.
///
/// SUPABASE_URL must be the project URL from the dashboard's Connect dialog
/// (`https://<project-ref>.supabase.co`). A dashboard address is normalised to
/// the project URL by [SupabaseConfig]; the old SUPABASE_PUBLISHABLE_KEY name
/// is accepted as an alias for SUPABASE_KEY.
const _supabaseUrl = String.fromEnvironment(SupabaseConfig.urlDefine);
const _supabaseKey = String.fromEnvironment(SupabaseConfig.keyDefine);
const _supabasePublishableKey = String.fromEnvironment(
  SupabaseConfig.publishableKeyDefine,
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _initSupabase();
  runApp(YuikalApp(repository: createAnimeRepository()));
}

/// Initialises Supabase only when both values were compiled in.
/// Skips silently during unit tests and plain `flutter run` without defines.
/// A malformed value disables the backend instead of crashing the app; the
/// reason contains no credentials and is printed for the developer.
Future<void> _initSupabase() async {
  final SupabaseConfig? config;
  try {
    config = SupabaseConfig.resolve(
      rawUrl: _supabaseUrl,
      rawKey: _supabaseKey.isNotEmpty ? _supabaseKey : _supabasePublishableKey,
    );
  } on SupabaseConfigException catch (error) {
    debugPrint('Supabase is disabled: ${error.message}');
    return;
  }
  if (config == null) return;
  await Supabase.initialize(
    url: config.url,
    publishableKey: config.key,
    // Disable Realtime for now; re-enable when live feed features are built.
    realtimeClientOptions: const RealtimeClientOptions(eventsPerSecond: 0),
  );
}

class YuikalApp extends StatelessWidget {
  const YuikalApp({
    super.key,
    required this.repository,
    this.auth,
    this.watchlist,
  });

  final AnimeRepository repository;
  final AuthService? auth;

  /// Null in the app (uses the Supabase-backed singleton). Tests pass a fake.
  final WatchlistService? watchlist;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'YUIKAL',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      // Keeps the layout tidy when the phone uses very large text.
      builder: (context, child) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: child!,
        ),
      ),
      home: AuthGate(repository: repository, auth: auth, watchlist: watchlist),
    );
  }
}
