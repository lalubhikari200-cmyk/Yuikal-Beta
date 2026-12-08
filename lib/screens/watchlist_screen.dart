import 'package:material_ui/material_ui.dart';

import '../auth/auth_service.dart';
import '../data/anime_repository.dart';
import '../data/supabase/watchlist_service.dart';
import '../models/anime.dart';
import '../models/anime_details.dart';
import '../theme.dart';
import '../widgets/poster_image.dart';
import '../widgets/press_card.dart';
import '../widgets/show_message.dart';
import '../widgets/status_views.dart';
import 'anime_details_screen.dart';

/// The Watchlist tab: every anime the signed-in user has saved.
///
/// Reuses [WatchlistService] for the saved ids and the add/remove toggle,
/// and [AnimeRepository.details] (the same call Details screen makes) for
/// each anime's poster, title and stats. Updates live: it listens to the
/// same [WatchlistService] the Details screen and Home banner write to, so
/// saving or removing an anime anywhere in the app updates this screen too.
class WatchlistScreen extends StatefulWidget {
  const WatchlistScreen({
    super.key,
    required this.repository,
    this.auth,
    this.watchlist,
  });

  final AnimeRepository repository;
  final AuthService? auth;

  /// Defaults to the app-wide wishlist. Tests pass their own.
  final WatchlistService? watchlist;

  @override
  State<WatchlistScreen> createState() => _WatchlistScreenState();
}

class _WatchlistScreenState extends State<WatchlistScreen> {
  /// Cached per-anime detail fetches, so scrolling or an unrelated save
  /// elsewhere does not re-request anime that are already loaded.
  final _details = <AnimeId, Future<AnimeDetails>>{};

  AuthService get _auth => widget.auth ?? authService;
  WatchlistService get _watchlist => widget.watchlist ?? watchlistService;

  @override
  void initState() {
    super.initState();
    // Loading the list itself is MainShell's job (it starts the sync once,
    // for every tab, as soon as the signed-in shell appears) — this screen
    // only listens and renders, the same split Home and Details screens use
    // for the watchlist toggle.
    _watchlist.addListener(_onWatchlistChanged);
  }

  @override
  void dispose() {
    _watchlist.removeListener(_onWatchlistChanged);
    super.dispose();
  }

  void _onWatchlistChanged() {
    if (mounted) setState(() {});
  }

  void _retryDetails(AnimeId id) {
    setState(() => _details.remove(id));
  }

  Future<AnimeDetails> _detailsFor(AnimeId id) =>
      _details.putIfAbsent(id, () => widget.repository.details(id));

  @override
  Widget build(BuildContext context) {
    final auth = _auth;
    final watchlist = _watchlist;

    final Widget body;
    if (!auth.isConfigured) {
      // Worded differently from ProfileScreen's identical-meaning message:
      // both screens are mounted at once (MainShell keeps every tab alive),
      // so the two texts must stay distinct or `find.text` in tests that
      // expect exactly one match would see both.
      body = const MessageView(
        'Backend keys are not configured, so your watchlist is unavailable.',
      );
    } else if (!watchlist.isSignedIn) {
      body = const MessageView(watchlistSignInHint);
    } else {
      body = _content(watchlist);
    }

    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Text(
              'Watchlist',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
            ),
          ),
          Expanded(child: body),
        ],
      ),
    );
  }

  Widget _content(WatchlistService watchlist) {
    final status = watchlist.status;
    if (status == WatchlistStatus.error) {
      return MessageView(
        watchlist.errorMessage ?? 'Could not load your watchlist.',
        onRetry: () => watchlist.sync(force: true),
      );
    }

    final ids = watchlist.savedIds;
    // A background refresh (e.g. a forced retry) keeps showing the
    // previous list instead of flashing a spinner over it; only an empty,
    // not-yet-ready list shows the spinner.
    if (ids.isEmpty && status != WatchlistStatus.ready) {
      return const LoadingView();
    }

    // Forget anime that are no longer saved (e.g. removed from the Details
    // screen while this tab was open), so a re-add fetches fresh details.
    _details.removeWhere((id, _) => !ids.contains(id));

    if (ids.isEmpty) {
      return const MessageView(
        'Your watchlist is empty. Add anime from their details page.',
      );
    }

    // Pre-fetch all details so we can group entries into Anime and Movies.
    final futures = ids.map((id) => _detailsFor(id)).toList();
    return FutureBuilder<List<AnimeDetails?>> (
      future: Future.wait(
        futures.map((f) => f.then<AnimeDetails?>((d) => d).catchError((_) => null)),
      ),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const LoadingView();
        }

        final results = snapshot.data ?? <AnimeDetails?>[];
        final animeItems = <AnimeDetails>[];
        final movieItems = <AnimeDetails>[];
        final failedIds = <AnimeId>[];

        for (var i = 0; i < ids.length; i++) {
          final details = i < results.length ? results[i] : null;
          if (details == null) {
            failedIds.add(ids[i]);
          } else if (details.type?.toLowerCase() == 'movie') {
            movieItems.add(details);
          } else {
            // Unknown or missing type defaults to the Anime section so no
            // entry is lost.
            animeItems.add(details);
          }
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            const _SectionHeader('Anime'),
            if (animeItems.isEmpty)
              const _EmptySection('No anime in your watchlist.')
            else
              for (final details in animeItems)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _WatchlistTile(
                    key: ValueKey(details.id),
                    details: details,
                    repository: widget.repository,
                    watchlist: watchlist,
                    onRetryDetails: () => _retryDetails(details.id),
                  ),
                ),
            const SizedBox(height: 12),
            const _SectionHeader('Movies'),
            if (movieItems.isEmpty)
              const _EmptySection('No movies in your watchlist.')
            else
              for (final details in movieItems)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _WatchlistTile(
                    key: ValueKey(details.id),
                    details: details,
                    repository: widget.repository,
                    watchlist: watchlist,
                    onRetryDetails: () => _retryDetails(details.id),
                  ),
                ),
            if (failedIds.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (final id in failedIds)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _WatchlistTile(
                    key: ValueKey(id),
                    details: null,
                    failed: true,
                    repository: widget.repository,
                    watchlist: watchlist,
                    onRetryDetails: () => _retryDetails(id),
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}

/// One saved anime: poster, title, a couple of stats, and a button to
/// remove it. Shows its own small loading/error state while its details
/// are still being fetched, independently of the rest of the list.
class _WatchlistTile extends StatelessWidget {
  const _WatchlistTile({
    super.key,
    required this.details,
    this.failed = false,
    required this.repository,
    required this.watchlist,
    required this.onRetryDetails,
  });

  final AnimeDetails? details;
  final bool failed;
  final AnimeRepository repository;
  final WatchlistService watchlist;
  final VoidCallback onRetryDetails;

  Future<void> _remove(BuildContext context, AnimeId id) async {
    try {
      await watchlist.toggle(id);
    } on WatchlistException catch (error) {
      if (context.mounted) showMessage(context, error.message);
    }
  }

  void _open(BuildContext context, AnimeDetails details) => openAnimeDetails(
        context,
        repository,
        Anime(
          id: details.id,
          title: details.title,
          imageUrl: details.imageUrl,
          score: details.score,
          genres: details.genres,
          season: details.season,
          year: details.year,
          type: details.type,
        ),
        watchlist: watchlist,
      );

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    if (failed || details == null) {
      return _card(
        context,
        Row(
          children: [
            Expanded(
              child: Text(
                'This anime could not be loaded.',
                style: TextStyle(fontSize: 13, color: palette.mutedText),
              ),
            ),
            TextButton(
              onPressed: onRetryDetails,
              style: TextButton.styleFrom(foregroundColor: palette.link),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    final d = details!;
    final id = d.id;
    final pending = watchlist.isPending(id);
    final subtitle = [
      d.score == null ? 'Not rated' : '★ ${d.score!.toStringAsFixed(1)}',
      if (d.status != null) d.status!,
      if (d.episodes != null) '${d.episodes} eps',
    ].join(' · ');

    return PressCard(
      onTap: () => _open(context, d),
      child: _card(
        context,
        Row(
          children: [
            PosterImage(d.imageUrl, width: 56, height: 68, radius: 12),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    d.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(subtitle, style: TextStyle(fontSize: 12, color: palette.mutedText)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Remove from watchlist',
              onPressed: pending ? null : () => _remove(context, id),
              icon: pending
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: palette.violet),
                    )
                  : Icon(Icons.bookmark_rounded, color: palette.violet),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(BuildContext context, Widget child) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.cardBorder),
        boxShadow: palette.cardShadow,
      ),
      child: child,
    );
  }
}

/// A bold section header for the Anime / Movies groups.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Text(
        title,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// A muted empty-state line shown inside a section with no entries.
class _EmptySection extends StatelessWidget {
  const _EmptySection(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        message,
        style: TextStyle(fontSize: 13, color: context.palette.mutedText),
      ),
    );
  }
}
