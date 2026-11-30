import 'package:material_ui/material_ui.dart';

import '../auth/auth_service.dart';
import '../data/anime_repository.dart';
import '../data/supabase/watchlist_service.dart';
import '../theme.dart';
import '../widgets/bottom_nav.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'search_screen.dart';

/// Holds the fixed bottom bar and switches the screen above it.
class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    required this.repository,
    this.auth,
    this.watchlist,
  });

  final AnimeRepository repository;
  final AuthService? auth;
  final WatchlistService? watchlist;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tab = 0;

  final _searchKey = GlobalKey<SearchScreenState>();

  WatchlistService get _watchlist => widget.watchlist ?? watchlistService;

  late final List<Widget> _screens = [
    HomeScreen(
      repository: widget.repository,
      onSearch: _searchFromHome,
      watchlist: widget.watchlist,
    ),
    SearchScreen(
      key: _searchKey,
      repository: widget.repository,
      watchlist: widget.watchlist,
    ),
    _ProtectedComingSoon('Watchlist', auth: widget.auth),
    ProfileScreen(auth: widget.auth, watchlist: widget.watchlist),
  ];

  @override
  void initState() {
    super.initState();
    // Load this account's wishlist once the signed-in shell is on screen.
    // Deferred so the listeners in the children are attached before it notifies.
    final service = _watchlist;
    Future.microtask(() {
      if (mounted) service.sync(force: true);
    });
  }

  @override
  void dispose() {
    // Covers every way the signed-in shell goes away (sign-out, expired
    // session), not only the Profile button. Deferred so the children can
    // detach their listeners first.
    Future.microtask(_watchlist.clear);
    super.dispose();
  }

  void _searchFromHome(String text) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _tab = 1);
    _searchKey.currentState?.search(text);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // All tabs stay alive (Home keeps its scroll position); only the
          // selected one is visible and touchable.
          for (var i = 0; i < _screens.length; i++)
            IgnorePointer(
              ignoring: i != _tab,
              child: ExcludeSemantics(
                excluding: i != _tab,
                child: ExcludeFocus(
                  excluding: i != _tab,
                  child: AnimatedOpacity(
                    opacity: i == _tab ? 1 : 0,
                    duration: const Duration(milliseconds: 250),
                    child: SizedBox.expand(child: _screens[i]),
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: BottomNav(
        selected: _tab,
        onSelected: (index) {
          FocusManager.instance.primaryFocus?.unfocus();
          setState(() => _tab = index);
        },
      ),
    );
  }
}

class _ProtectedComingSoon extends StatelessWidget {
  const _ProtectedComingSoon(this.name, {this.auth});

  final String name;
  final AuthService? auth;

  @override
  Widget build(BuildContext context) {
    final service = auth ?? authService;
    final message = (service.isConfigured && !service.isSignedIn)
        ? 'Please sign in to view your ${name.toLowerCase()}.'
        : '$name screen is coming soon';

    return Center(
      child: Text(
        message,
        style: const TextStyle(color: AppColors.mutedText),
      ),
    );
  }
}
