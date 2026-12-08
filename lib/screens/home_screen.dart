import 'package:material_ui/material_ui.dart';

import '../data/anime_repository.dart';
import '../data/supabase/watchlist_service.dart';
import '../models/anime.dart';
import '../theme.dart';

import 'anime_details_screen.dart';
import 'section_list_screen.dart';
import '../widgets/anime_row.dart';
import '../widgets/anime_section.dart';
import '../widgets/home_header.dart';
import '../widgets/section_title.dart';
import '../widgets/trending_banner.dart';
import '../widgets/update_tile.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.repository,
    required this.onSearch,
    this.watchlist,
  });

  final AnimeRepository repository;
  final ValueChanged<String> onSearch;

  /// Null in the app (uses the Supabase-backed singleton). Tests pass a fake.
  final WatchlistService? watchlist;

  @override
  Widget build(BuildContext context) {
    const sectionGap = SizedBox(height: 18);
    const titleGap = SizedBox(height: 4);
    void open(Anime anime) => openAnimeDetails(
          context,
          repository,
          anime,
          watchlist: watchlist,
        );

      void navigateToSectionList(String title, Future<List<Anime>> Function() loadFn) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => SectionListScreen(
              title: title,
              repository: repository,
              load: loadFn,
              watchlist: watchlist,
            ),
          ),
        );
      }

    // SingleChildScrollView keeps every section alive, so the banner page and
    // watchlist button do not reset while scrolling.
    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        key: const PageStorageKey('home'),
        padding: const EdgeInsets.only(top: 16, bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: HomeHeader(onSearch: onSearch),
            ),
            sectionGap,
            SectionTitle(
              'Trending Anime',
              onSeeAll: () => navigateToSectionList('Trending Anime', repository.trending),
            ),
            titleGap,
            AnimeSection(
              load: repository.trending,
              height: 235,
              builder: (items) => TrendingBanner(
                items: items,
                onOpen: open,
                watchlist: watchlist,
              ),
            ),
            sectionGap,
            SectionTitle(
              'Ongoing Anime',
              onSeeAll: () => navigateToSectionList('Ongoing Anime', repository.ongoing),
            ),
            titleGap,
            AnimeSection(
              load: repository.ongoing,
              height: 224,
              builder: (items) => AnimeRow(
                items: items,
                subtitle: (anime) => anime.ratingAndGenre,
                onOpen: open,
              ),
            ),
            sectionGap,
            SectionTitle(
              'Upcoming Anime',
              onSeeAll: () => navigateToSectionList('Upcoming Anime', repository.upcoming),
            ),
            titleGap,
            AnimeSection(
              load: repository.upcoming,
              height: 224,
              builder: (items) => AnimeRow(
                items: items,
                subtitle: (anime) => anime.releaseAndGenre,
                onOpen: open,
                subtitleColor: context.palette.upcoming,
              ),
            ),
            sectionGap,
            SectionTitle(
              'Movies',
              onSeeAll: () => navigateToSectionList('Movies', repository.movies),
            ),
            titleGap,
            AnimeSection(
              load: repository.movies,
              height: 235,
              builder: (items) => TrendingBanner(
                items: items,
                onOpen: open,
                watchlist: watchlist,
              ),
            ),
            sectionGap,
            SectionTitle(
              'Recently Updated',
              onSeeAll: () => navigateToSectionList('Recently Updated', repository.recentlyAired),
            ),
            titleGap,
            AnimeSection(
              load: repository.recentlyAired,
              height: 280,
              builder: (items) => Column(
                children: [
                  for (final anime in items)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                      child: UpdateTile(
                        anime,
                        subtitle: anime.broadcast?.label ?? anime.ratingAndGenre,
                        onOpen: open,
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
}
