import 'package:material_ui/material_ui.dart';

import '../data/anime_exception.dart';
import '../data/anime_repository.dart';
import '../data/supabase/watchlist_service.dart';
import '../models/anime.dart';
import 'anime_details_screen.dart';
import '../theme.dart';
import '../widgets/status_views.dart';
import '../widgets/update_tile.dart';

/// A reusable screen that lists anime for a given section.
///
/// Used by the Home screen's "See all" buttons to show the full list
/// of a category (Trending, Ongoing, Upcoming, Movies, Recently Updated).
class SectionListScreen extends StatefulWidget {
  const SectionListScreen({
    super.key,
    required this.title,
    required this.repository,
    required this.load,
    this.watchlist,
  });

  final String title;
  final AnimeRepository repository;
  final Future<List<Anime>> Function() load;
  final WatchlistService? watchlist;

  @override
  State<SectionListScreen> createState() => _SectionListScreenState();
}

class _SectionListScreenState extends State<SectionListScreen> {
  List<Anime>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await widget.load();
      if (mounted) setState(() => _items = items);
    } on AnimeException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Something went wrong while loading.');
      }
    }
  }

  void _retry() {
    setState(() {
      _error = null;
      _items = null;
    });
    _load();
  }

  void _open(Anime anime) {
    openAnimeDetails(
      context,
      widget.repository,
      anime,
      watchlist: widget.watchlist,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: palette.background,
        foregroundColor: palette.text,
        elevation: 0,
      ),
      body: _body(),
    );
  }

  Widget _body() {
    final items = _items;
    final error = _error;

    if (error != null) {
      return MessageView(error, onRetry: _retry);
    }
    if (items == null) {
      return const LoadingView();
    }
    if (items.isEmpty) {
      return const MessageView('Nothing to show right now.');
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      itemCount: items.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final anime = items[index];
        return UpdateTile(
          anime,
          subtitle: anime.ratingAndGenre,
          onOpen: _open,
        );
      },
    );
  }
}