import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth/auth_gate.dart';
import 'auth/auth_service.dart';
import 'data/anime_repository.dart';
import 'data/create_repository.dart';
import 'data/supabase/watchlist_service.dart';
import 'theme.dart';

/// Supabase credentials are supplied at build time:
///
///   flutter run --dart-define-from-file=dart_defines/local.json
///
/// The app starts normally without them (Supabase features are simply inactive).
/// Never pass credentials as plain --dart-define on a shared terminal.
const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _supabaseKey = String.fromEnvironment('SUPABASE_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _initSupabase();
  runApp(YuikalApp(repository: createAnimeRepository()));
}

/// Initialises Supabase only when both values were compiled in.
/// Skips silently during unit tests and plain `flutter run` without defines.
Future<void> _initSupabase() async {
  if (_supabaseUrl.isEmpty || _supabaseKey.isEmpty) return;
  await Supabase.initialize(
    url: _supabaseUrl,
    publishableKey: _supabaseKey,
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
