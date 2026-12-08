import 'package:material_ui/material_ui.dart';

import '../auth/auth_service.dart';
import '../data/supabase/watchlist_service.dart';
import '../theme.dart';
import '../theme_controller.dart';
import '../widgets/status_views.dart';

/// Account profile tab. Protected against logged-out access when Supabase is active.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.auth, this.watchlist});

  final AuthService? auth;

  /// Null in the app (uses the Supabase-backed singleton). Tests pass a fake.
  final WatchlistService? watchlist;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ThemeSelector extends StatefulWidget {
  const _ThemeSelector();

  @override
  State<_ThemeSelector> createState() => _ThemeSelectorState();
}

class _ThemeSelectorState extends State<_ThemeSelector> {
  @override
  Widget build(BuildContext context) {
    final tc = themeController;
    final currentMode = tc.mode;

    return Wrap(
      spacing: 4,
      children: [
        const Text('Theme: ', style: TextStyle(fontSize: 14)),
        TextButton(
          onPressed: () => tc.setMode(ThemeMode.light),
          child: Text(
            'Light',
            style: TextStyle(
              fontWeight: currentMode == ThemeMode.light
                  ? FontWeight.w700
                  : FontWeight.w400,
            ),
          ),
        ),
        TextButton(
          onPressed: () => tc.setMode(ThemeMode.dark),
          child: Text(
            'Dark',
            style: TextStyle(
              fontWeight: currentMode == ThemeMode.dark
                  ? FontWeight.w700
                  : FontWeight.w400,
            ),
          ),
        ),
        TextButton(
          onPressed: () => tc.setMode(ThemeMode.system),
          child: Text(
            'System',
            style: TextStyle(
              fontWeight: currentMode == ThemeMode.system
                  ? FontWeight.w700
                  : FontWeight.w400,
            ),
          ),
        ),
      ],
    );
  }
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _signingOut = false;

  AuthService get _auth => widget.auth ?? authService;

  Future<void> _signOut() async {
    if (_signingOut) return;
    setState(() => _signingOut = true);
    await _auth.signOut();
    // Forget this account's saved anime so the next user never sees them.
    (widget.watchlist ?? watchlistService).clear();
    if (mounted) setState(() => _signingOut = false);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final auth = _auth;
    if (!auth.isConfigured) {
      return const SafeArea(
        bottom: false,
        child: MessageView('Sign in is unavailable without backend keys.'),
      );
    }

    final user = auth.currentUser;
    if (user == null) {
      return const SafeArea(
        bottom: false,
        child: MessageView('Please sign in to view your profile.'),
      );
    }

    final email = user.email ?? 'Signed in';
    final confirmed = user.emailConfirmedAt != null;

    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Profile',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: palette.card,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: palette.cardBorder),
                boxShadow: palette.cardShadow,
              ),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: palette.navPill,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.person_outline_rounded,
                      size: 26,
                      color: palette.lavender,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          confirmed ? 'Email verified' : 'Verification pending',
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.mutedText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                onPressed: _signingOut ? null : _signOut,
                style: OutlinedButton.styleFrom(
                  foregroundColor: palette.lavender,
                  side: BorderSide(color: palette.border),
                  backgroundColor: palette.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: _signingOut
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: palette.lavender,
                        ),
                      )
                    : const Icon(Icons.logout_rounded, size: 18),
                label: Text(_signingOut ? 'Signing out...' : 'Log Out'),
              ),
            ),
            const SizedBox(height: 20),
            _ThemeSelector(),
          ],
        ),
      ),
    );
  }
}
