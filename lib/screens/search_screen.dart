import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/anime_exception.dart';
import '../data/anime_repository.dart';
import '../data/supabase/watchlist_service.dart';
import '../models/anime.dart';
import 'anime_details_screen.dart';
import '../widgets/search_field.dart';
import '../widgets/status_views.dart';
import '../widgets/update_tile.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.repository, this.watchlist});

  final AnimeRepository repository;

  /// Null in the app (uses the Supabase-backed singleton). Tests pass a fake.
  final WatchlistService? watchlist;

  @override
  State<SearchScreen> createState() => SearchScreenState();
}

class SearchScreenState extends State<SearchScreen> {
  /// Wait this long after the last key press before searching.
  static const debounce = Duration(milliseconds: 500);

  final _controller = TextEditingController();
  Timer? _timer;
  int _request = 0; // Replies to older requests are ignored.
  String _query = '';
  List<Anime>? _results;
  String? _error;

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  /// Used by the search bar on the Home screen.
  void search(String text) {
    _controller.text = text;
    _start(text, wait: Duration.zero);
  }

  void _start(String text, {Duration wait = debounce}) {
    final query = text.trim();
    // Typing a space or pressing search again must not repeat a request.
    if (query == _query && _error == null && _timer?.isActive != true) return;

    _timer?.cancel();
    _request++;
    setState(() {
      _query = query;
      _results = null;
      _error = null;
    });
    if (query.length < 2) return;

    if (wait == Duration.zero) {
      _fetch();
    } else {
      _timer = Timer(wait, _fetch);
    }
  }

  /// Always ends in results or an error message, never a permanent spinner.
  /// Anything that is not an [AnimeException] gets a generic message: the
  /// technical details are never shown to the user.
  Future<void> _fetch() async {
    if (!mounted) return;
    final request = ++_request;
    setState(() => _error = null);
    try {
      final results = await widget.repository.search(_query);
      if (mounted && request == _request) setState(() => _results = results);
    } on AnimeException catch (error) {
      if (mounted && request == _request) setState(() => _error = error.message);
    } catch (_) {
      if (mounted && request == _request) {
        setState(() => _error = 'Something went wrong. Please try again.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Search Anime',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                SearchField(
                  controller: _controller,
                  onChanged: _start,
                  onSubmitted: (text) => _start(text, wait: Duration.zero),
                ),
              ],
            ),
          ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    final error = _error;
    final results = _results;
    if (_query.length < 2) {
      return const MessageView('Type at least 2 letters to search.');
    }
    if (error != null) return MessageView(error, onRetry: _fetch);
    if (results == null) return const LoadingView();
    if (results.isEmpty) return MessageView('No anime found for "$_query".');

    return ListView.separated(
      key: ValueKey(_query),
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      itemCount: results.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final anime = results[index];
        return UpdateTile(
          anime,
          subtitle: [anime.ratingLabel, ...anime.genres.take(3)].join(' · '),
          onOpen: (anime) => openAnimeDetails(
            context,
            widget.repository,
            anime,
            watchlist: widget.watchlist,
          ),
        );
      },
    );
  }
}
