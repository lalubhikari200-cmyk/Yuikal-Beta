import 'package:material_ui/material_ui.dart';

import '../data/anime_exception.dart';
import '../data/anime_repository.dart';
import '../data/supabase/episode_progress_service.dart';
import '../data/supabase/supabase_client.dart';
import '../data/supabase/watchlist_service.dart';
import '../models/anime.dart';
import '../models/anime_details.dart';
import '../theme.dart';
import '../widgets/poster_image.dart';
import '../widgets/show_message.dart';
import '../widgets/status_views.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens the details page for [anime]. Used by Home and Search.
void openAnimeDetails(
  BuildContext context,
  AnimeRepository repository,
  Anime anime, {
  WatchlistService? watchlist,
}) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => AnimeDetailsScreen(
        repository: repository,
        anime: anime,
        watchlist: watchlist,
      ),
    ),
  );
}

/// Full page for one anime. [anime] is only used to show its title and
/// poster while the full details load.
class AnimeDetailsScreen extends StatefulWidget {
  const AnimeDetailsScreen({
    super.key,
    required this.repository,
    required this.anime,
    this.watchlist,
    this.episodeProgress,
  });

  final AnimeRepository repository;
  final Anime anime;

  /// Defaults to the app-wide wishlist. Tests pass their own.
  final WatchlistService? watchlist;

  /// Defaults to a Supabase-backed service. Tests pass their own.
  final EpisodeProgressService? episodeProgress;

  @override
  State<AnimeDetailsScreen> createState() => _AnimeDetailsScreenState();
}

class _AnimeDetailsScreenState extends State<AnimeDetailsScreen> {
  late Future<AnimeDetails> _future;
  EpisodeProgressService? _progress;

  WatchlistService get _watchlist => widget.watchlist ?? watchlistService;

  @override
  void initState() {
    super.initState();
    _future = _load();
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

  /// Saves or removes this anime. Signed-out users get a sign-in hint instead.
  Future<void> _toggleWatchlist() async {
    final service = _watchlist;
    if (!service.isSignedIn) {
      showMessage(context, watchlistSignInHint);
      return;
    }
    try {
      await service.toggle(widget.anime.id);
    } on WatchlistException catch (error) {
      if (mounted) showMessage(context, error.message);
    }
  }

  Future<AnimeDetails> _load() async {
    final details = await widget.repository.details(widget.anime.id);
    final streaming = await widget.repository.streaming(widget.anime.id);
    return AnimeDetails(
      id: details.id,
      title: details.title,
      titleJapanese: details.titleJapanese,
      alternativeTitles: details.alternativeTitles,
      imageUrl: details.imageUrl,
      synopsis: details.synopsis,
      background: details.background,
      type: details.type,
      status: details.status,
      episodes: details.episodes,
      score: details.score,
      scoredBy: details.scoredBy,
      rank: details.rank,
      popularity: details.popularity,
      members: details.members,
      ageRating: details.ageRating,
      source: details.source,
      duration: details.duration,
      aired: details.aired,
      season: details.season,
      year: details.year,
      broadcast: details.broadcast,
      genres: details.genres,
      themes: details.themes,
      studios: details.studios,
      trailer: details.trailer,
      streaming: streaming,
    );
  }

  void _retry() {
    setState(() {
      _future = _load();
    });
  }

  /// Opens the YouTube trailer video in the YouTube app, with browser fallback.
  Future<void> _openTrailer(AnimeTrailer? trailer) async {
    if (trailer == null || trailer.youtubeId == null) return;
    final url = 'https://www.youtube.com/watch?v=${trailer.youtubeId}';
    if (!await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)) {
      // Fallback: could not launch; silently ignore or show a brief hint.
      return;
    }
  }

  /// Opens a streaming provider URL in the browser.
  Future<void> _openStreaming(ExternalLink link) async {
    final url = link.url;
    if (url == null || (!url.startsWith('http://') && !url.startsWith('https://'))) {
      return;
    }
    if (!await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)) {
      // Fallback: could not launch; silently ignore or show a brief hint.
      return;
    }
  }

  EpisodeProgressService _progressFor(AnimeDetails details) {
    // Reuse the already-created service on subsequent rebuilds.
    if (_progress != null) return _progress!;
    if (widget.episodeProgress != null) {
      _progress = widget.episodeProgress!;
      return _progress!;
    }
    String? userId() => supabaseClient?.auth.currentUser?.id;
    _progress = EpisodeProgressService(
      store: SupabaseEpisodeProgressStore(),
      userId: userId,
      animeId: widget.anime.id,
      totalEpisodes: details.episodes,
    );
    return _progress!;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(
          widget.anime.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      body: FutureBuilder<AnimeDetails>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            final error = snapshot.error;
            final message = error is AnimeException
                ? error.message
                : 'Something went wrong while loading.';
            return MessageView(message, onRetry: _retry);
          }
          final details = snapshot.data;
          if (details == null) return const LoadingView();

          // Lazy-init episode progress service when details are available.
          final progress = _progressFor(details);

          return _DetailsBody(
            details: details,
            fallbackImage: widget.anime.imageUrl,
            saved: _watchlist.isSaved(widget.anime.id),
            pending: _watchlist.isPending(widget.anime.id),
            onToggleWatchlist: _toggleWatchlist,
            onTrailer: _openTrailer,
            progress: progress,
            streaming: snapshot.data!.streaming,
            onOpenStreaming: _openStreaming,
          );
        },
      ),
    );
  }
}

class _DetailsBody extends StatelessWidget {
  const _DetailsBody({
    required this.details,
    required this.fallbackImage,
    required this.saved,
    required this.pending,
    required this.onToggleWatchlist,
    required this.onTrailer,
    this.progress, // optional EpisodeProgressService
    this.streaming, // optional List<ExternalLink>
    this.onOpenStreaming, // optional streaming callback
  });

  final AnimeDetails details;
  final String? fallbackImage;
  final bool saved;
  final bool pending;
  final VoidCallback onToggleWatchlist;
  final Future<void> Function(AnimeTrailer?) onTrailer;
  final EpisodeProgressService? progress;
  final List<ExternalLink>? streaming;
  final Future<void> Function(ExternalLink)? onOpenStreaming;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final image = details.imageUrl ?? fallbackImage;
    final synopsis = details.synopsis;
    final background = details.background;
    final hasEpisodes = details.episodes != null;

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(details: details, image: image),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 16),
                _Stats(details: details),
                const SizedBox(height: 18),
                _WatchlistButton(
                  added: saved,
                  pending: pending,
                  onPressed: onToggleWatchlist,
                ),
                if (hasEpisodes) ...[
                  const _SectionTitle('Episode Progress'),
                  _EpisodeProgress(
                    progress: progress,
                    episodes: details.episodes!,
                  ),
                ],
                if (synopsis != null) ...[
                  const _SectionTitle('Synopsis'),
                  Text(
                    synopsis,
                    style: TextStyle(fontSize: 14, height: 1.5, color: palette.lavender),
                  ),
                ],
                if (background != null) ...[
                  const _SectionTitle('Background'),
                  Text(
                    background,
                    style: TextStyle(fontSize: 14, height: 1.5, color: palette.lavender),
                  ),
                ],
                _Chips(title: 'Genres', items: details.genres),
                _Chips(title: 'Themes', items: details.themes),
                _Chips(title: 'Studios', items: details.studios),
                _TrailerSection(trailer: details.trailer, onOpen: onTrailer),
                _StreamingSection(streaming: streaming, onOpen: onOpenStreaming),
                _InfoCard(details: details),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Episode progress section with checkboxes, watched count, total, and percent.
class _EpisodeProgress extends StatefulWidget {
  const _EpisodeProgress({
    required this.progress,
    required this.episodes,
  });

  final EpisodeProgressService? progress;
  final int episodes;

  @override
  State<_EpisodeProgress> createState() => _EpisodeProgressState();
}

class _EpisodeProgressState extends State<_EpisodeProgress> {
  @override
  void initState() {
    super.initState();
    final p = widget.progress;
    if (p != null) {
      p.addListener(_onChanged);
      if (p.status == EpisodeProgressStatus.idle) {
        p.sync();
      }
    }
  }

  @override
  void dispose() {
    widget.progress?.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _toggle(int episode, bool completed) async {
    final p = widget.progress;
    if (p == null) return;
    if (!p.isSignedIn) {
      if (mounted) showMessage(context, episodeProgressSignInHint);
      return;
    }
    try {
      await p.toggleEpisode(episode, completed);
    } catch (error) {
      if (mounted) {
        showMessage(
          context,
          EpisodeProgressException.friendly(error).message,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final p = widget.progress;
    final total = widget.episodes;

    if (p == null) {
      return const SizedBox.shrink();
    }

    // Loading state
    if (p.status == EpisodeProgressStatus.loading &&
        p.completedEpisodes.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: CircularProgressIndicator(color: palette.violet),
        ),
      );
    }

    // Error state
    if (p.status == EpisodeProgressStatus.error) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            p.errorMessage ?? 'Could not load episode progress.',
            style: TextStyle(fontSize: 13, color: palette.mutedText),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => p.sync(force: true),
            style: TextButton.styleFrom(foregroundColor: palette.link),
            child: const Text('Retry'),
          ),
        ],
      );
    }

    // Signed-out state
    if (!p.isSignedIn) {
      return Text(
        episodeProgressSignInHint,
        style: TextStyle(fontSize: 13, color: palette.mutedText),
      );
    }

    final watched = p.watchedCount;
    final percent = p.progressPercent;
    final percentText = percent == null
        ? ''
        : ' · ${(percent * 100).toStringAsFixed(0)}%';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$watched / $total episodes$percentText',
          style: TextStyle(fontSize: 13, color: palette.mutedText),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            for (int i = 1; i <= total; i++)
              SizedBox(
                width: 40,
                height: 40,
                child: Checkbox(
                  value: p.completedEpisodes.contains(i),
                  onChanged: p.isPending(i)
                      ? null
                      : (value) => _toggle(i, value ?? false),
                  activeColor: palette.violet,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.details, required this.image});

  final AnimeDetails details;
  final String? image;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final japanese = details.titleJapanese;
    return Stack(
      children: [
        SizedBox(
          height: 300,
          width: double.infinity,
          child: PosterImage(image, radius: 0),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [const Color(0x00080610), palette.background],
                stops: const [0.4, 1],
              ),
            ),
          ),
        ),
        Positioned(
          left: 20,
          right: 20,
          bottom: 12,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                details.title,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
              ),
              if (japanese != null) ...[
                const SizedBox(height: 4),
                Text(japanese, style: TextStyle(fontSize: 14, color: palette.mutedText)),
              ],
              if (details.alternativeTitles.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  details.alternativeTitles.take(3).join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: palette.mutedText),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Score, status, episodes and type shown as four small tiles.
class _Stats extends StatelessWidget {
  const _Stats({required this.details});

  final AnimeDetails details;

  @override
  Widget build(BuildContext context) {
    final score = details.score;
    final episodes = details.episodes;
    return Row(
      children: [
        _StatTile(
          label: 'Score',
          value: score == null ? '—' : '★ ${score.toStringAsFixed(1)}',
        ),
        _StatTile(label: 'Episodes', value: episodes == null ? '—' : '$episodes'),
        _StatTile(label: 'Status', value: details.status ?? '—'),
        _StatTile(label: 'Type', value: details.type ?? '—'),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: palette.cardBorder),
        ),
        child: Column(
          children: [
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 11, color: palette.mutedText)),
          ],
        ),
      ),
    );
  }
}

class _WatchlistButton extends StatelessWidget {
  const _WatchlistButton({
    required this.added,
    required this.pending,
    required this.onPressed,
  });

  final bool added;

  /// True while a save or remove is waiting for the server; taps are ignored.
  final bool pending;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SizedBox(
      height: 50,
      child: FilledButton(
        onPressed: pending ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: added ? palette.navPill : palette.purple,
          foregroundColor: added ? palette.lavender : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: Text(
          added ? '✓ In Watchlist' : '+ Add to Watchlist',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 8),
      child: Text(
        text,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// A wrap of small labels. Shows nothing when the list is empty.
class _Chips extends StatelessWidget {
  const _Chips({required this.title, required this.items});

  final String title;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(title),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final item in items)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: palette.navPill,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  item,
                  style: TextStyle(fontSize: 12, color: palette.lavender),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// A trailer section shown when the Tenrai API provides YouTube trailer info.
/// Shows a clean empty state when no trailer is available.
class _TrailerSection extends StatelessWidget {
  const _TrailerSection({
    required this.trailer,
    required this.onOpen,
  });

  final AnimeTrailer? trailer;
  final Future<void> Function(AnimeTrailer?) onOpen;

  @override
  Widget build(BuildContext context) {
    final t = trailer;
    if (t == null || t.youtubeId == null || t.youtubeId!.isEmpty) {
      return const SizedBox.shrink();
    }

    final title = t.title ?? 'Trailer';
    final views = t.views != null ? '(${t.views} views)' : '';

    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 8),
      child: InkWell(
        onTap: () async => await onOpen(t),
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // YouTube thumbnail with loading placeholder and error fallback
            _YouTubeThumbnail(
              youtubeId: t.youtubeId!,
              fallbackTitle: '$title $views',
            ),
            // Play icon overlay positioned absolutely
            const Positioned(
              top: 8,
              left: 8,
              child: Icon(
                Icons.play_arrow,
                color: Colors.white,
                size: 28,
              ),
            ),
            // Title and views at bottom
            Positioned(
              bottom: 8,
              left: 8,
              right: 8,
              child: Text(
                '$title $views',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A section showing streaming provider links from Tenrai.
/// Provider names are clickable cards that open the streaming URL.
class _StreamingSection extends StatelessWidget {
  const _StreamingSection({
    required this.streaming,
    required this.onOpen,
  });

  final List<ExternalLink>? streaming;
  final Future<void> Function(ExternalLink)? onOpen;

  @override
  Widget build(BuildContext context) {
    final links = streaming ?? const [];

    // Deduplicate by URL, keeping first occurrence
    final seen = <String>{};
    final unique = <ExternalLink>[];
    for (final link in links) {
      final url = link.url;
      if (url == null) continue;
      if (!seen.contains(url)) {
        seen.add(url);
        unique.add(link);
      }
    }

    if (unique.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle('Where to Watch'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final link in unique)
              _StreamingCard(
                link: link,
                onOpen: onOpen,
              ),
          ],
        ),
      ],
    );
  }
}

/// A clickable card for a streaming provider link.
class _StreamingCard extends StatelessWidget {
  const _StreamingCard({
    required this.link,
    required this.onOpen,
  });

  final ExternalLink link;
  final Future<void> Function(ExternalLink)? onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return InkWell(
      onTap: () {
        onOpen?.call(link);
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: palette.navPill,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              link.name ?? '',
              style: TextStyle(
                fontSize: 12,
                color: palette.lavender,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.open_in_new,
              size: 16,
              color: palette.mutedText,
            ),
          ],
        ),
      ),
    );
  }
}

/// YouTube thumbnail widget with loading placeholder and error fallback.
class _YouTubeThumbnail extends StatelessWidget {
  const _YouTubeThumbnail({
    required this.youtubeId,
    required this.fallbackTitle,
  });

  final String youtubeId;
  final String fallbackTitle;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final imageUrl =
        'https://img.youtube.com/vi/$youtubeId/hqdefault.jpg';

    final placeholder = ColoredBox(
      color: palette.surface,
      child: Center(
        child: Icon(Icons.image_outlined, color: palette.violet),
      ),
    );

    return Image.network(
      imageUrl,
      fit: BoxFit.cover,
      width: double.infinity,
      height: 200,
      excludeFromSemantics: true,
      frameBuilder: (context, child, frame, loadedNow) =>
          loadedNow || frame != null ? child : placeholder,
      errorBuilder: (context, error, stack) => placeholder,
    );
  }
}

/// Key facts in label/value rows. Rows with no value are left out.
class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.details});

  final AnimeDetails details;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final rows = <(String, String?)>[
      ('Aired', details.aired),
      ('Broadcast', details.broadcast),
      ('Season', _season(details)),
      ('Duration', details.duration),
      ('Source', details.source),
      ('Age rating', details.ageRating),
      ('Rank', details.rank == null ? null : '#${details.rank}'),
      ('Popularity', details.popularity == null ? null : '#${details.popularity}'),
      ('Members', details.members == null ? null : _formatCount(details.members!)),
      ('Scored by', details.scoredBy == null ? null : _formatCount(details.scoredBy!)),
    ].where((row) => row.$2 != null).toList();

    if (rows.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: palette.cardBorder),
          boxShadow: palette.cardShadow,
        ),
        child: Column(
          children: [
            for (final (label, value) in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 100,
                      child: Text(
                        label,
                        style: TextStyle(fontSize: 13, color: palette.mutedText),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        value!,
                        style: TextStyle(fontSize: 13, color: palette.text),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String? _season(AnimeDetails d) {
    final name = d.season;
    final parts = [
      if (name != null && name.isNotEmpty) '${name[0].toUpperCase()}${name.substring(1)}',
      if (d.year != null) '${d.year}',
    ];
    return parts.isEmpty ? null : parts.join(' ');
  }

  static String _formatCount(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }
}