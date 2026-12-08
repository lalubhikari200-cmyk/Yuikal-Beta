import 'package:material_ui/material_ui.dart';

import '../data/supabase/watchlist_service.dart';
import '../models/anime.dart';
import '../theme.dart';
import 'poster_image.dart';
import 'press_card.dart';
import 'show_message.dart';

/// Large swipeable banner with page dots.
class TrendingBanner extends StatefulWidget {
  const TrendingBanner({
    super.key,
    required this.items,
    required this.onOpen,
    this.watchlist,
  });

  final List<Anime> items;
  final ValueChanged<Anime> onOpen;

  /// Defaults to the app-wide wishlist. Tests pass their own.
  final WatchlistService? watchlist;

  @override
  State<TrendingBanner> createState() => _TrendingBannerState();
}

class _TrendingBannerState extends State<TrendingBanner> {
  final _controller = PageController();
  int _page = 0;

  WatchlistService get _service => widget.watchlist ?? watchlistService;

  @override
  void initState() {
    super.initState();
    _service.addListener(_onWatchlistChanged);
  }

  @override
  void dispose() {
    _service.removeListener(_onWatchlistChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onWatchlistChanged() {
    if (mounted) setState(() {});
  }

  /// Saves or removes [id]. Signed-out users get a sign-in hint instead.
  Future<void> _toggle(AnimeId id) async {
    final service = _service;
    if (!service.isSignedIn) {
      showMessage(context, watchlistSignInHint);
      return;
    }
    try {
      await service.toggle(id);
    } on WatchlistException catch (error) {
      if (mounted) showMessage(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      children: [
        SizedBox(
          height: 218,
          child: PageView.builder(
            controller: _controller,
            itemCount: widget.items.length,
            onPageChanged: (page) => setState(() => _page = page),
            itemBuilder: (context, index) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _slide(widget.items[index], index + 1),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < widget.items.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _page ? 20 : 5,
                height: 5,
                decoration: BoxDecoration(
                  color: i == _page ? palette.violet : palette.dotInactive,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _slide(Anime anime, int rank) {
    final palette = context.palette;
    final added = _service.isSaved(anime.id);
    final pending = _service.isPending(anime.id);
    final subtitle = [
      '#$rank Trending',
      if (anime.genres.isNotEmpty) anime.genres.first,
      anime.ratingLabel,
    ].join(' · ');
    return PressCard(
      onTap: () => widget.onOpen(anime),
      child: Container(
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: palette.bannerBorder),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Stack(
            fit: StackFit.expand,
            children: [
              PosterImage(anime.imageUrl, radius: 0),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  color: const Color(0xD108060D),
                  padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              anime.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                            ),
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12, color: Color(0xFFBDB5D6)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      FilledButton(
                        onPressed: pending ? null : () => _toggle(anime.id),
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.purple,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(added ? '✓ Added' : '+ Watchlist'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
