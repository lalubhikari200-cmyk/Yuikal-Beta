import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/anime_repository.dart';
import '../data/supabase/watchlist_service.dart';
import '../screens/login_screen.dart';
import '../screens/main_shell.dart';
import '../theme.dart';
import 'auth_service.dart';

/// Sits between [MaterialApp.home] and the rest of the app.
///
/// • When Supabase is NOT initialised (no credentials compiled in):
///   goes straight to [MainShell] — auth is simply inactive.
/// • When Supabase IS initialised:
///   restores any saved session immediately via `currentSession` and listens
///   to [AuthService.onAuthStateChange] to switch between [LoginScreen] and
///   [MainShell].
class AuthGate extends StatelessWidget {
  const AuthGate({
    super.key,
    required this.repository,
    this.auth,
    this.watchlist,
  });

  final AnimeRepository repository;
  final AuthService? auth;
  final WatchlistService? watchlist;

  @override
  Widget build(BuildContext context) {
    final service = auth ?? authService;

    // No credentials → skip auth entirely.
    if (!service.isConfigured) {
      return MainShell(repository: repository, auth: service, watchlist: watchlist);
    }

    return StreamBuilder<AuthState>(
      stream: service.onAuthStateChange,
      initialData: AuthState(
        AuthChangeEvent.initialSession,
        service.currentSession,
      ),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return Scaffold(
            body: Center(
              child: CircularProgressIndicator(color: context.palette.violet),
            ),
          );
        }

        final session = snapshot.data!.session;
        if (session != null) {
          return MainShell(repository: repository, auth: service, watchlist: watchlist);
        }
        return LoginScreen(auth: service);
      },
    );
  }
}
