import 'package:material_ui/material_ui.dart';

import '../data/anime_exception.dart';
import '../models/anime.dart';
import 'status_views.dart';

/// Loads one Home section and shows loading, error, empty or content.
class AnimeSection extends StatefulWidget {
  const AnimeSection({
    super.key,
    required this.load,
    required this.height,
    required this.builder,
  });

  final Future<List<Anime>> Function() load;

  /// Space kept while there is nothing to show yet.
  final double height;
  final Widget Function(List<Anime> items) builder;

  @override
  State<AnimeSection> createState() => _AnimeSectionState();
}

const _unexpectedError = 'Something went wrong while loading.';

class _AnimeSectionState extends State<AnimeSection> {
  List<Anime>? _items;
  String? _error;

  /// True while a request is running, so Retry cannot start a second one.
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Always ends in content or an error message, never a permanent spinner.
  /// Anything that is not an [AnimeException] gets a generic message: the
  /// technical details are never shown to the user.
  Future<void> _load() async {
    if (_loading) return;
    _loading = true;
    try {
      final items = await widget.load();
      if (mounted) {
        setState(() {
          _items = items;
          _error = null;
        });
      }
    } on AnimeException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = _unexpectedError);
    } finally {
      _loading = false;
    }
  }

  void _retry() {
    if (_loading) return;
    setState(() => _error = null);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final error = _error;
    if (items != null && items.isNotEmpty) return widget.builder(items);

    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: widget.height),
      child: error != null
          ? MessageView(error, onRetry: _retry)
          : items == null
              ? SizedBox(height: widget.height, child: const LoadingView())
              : MessageView('Nothing to show right now.', onRetry: _retry),
    );
  }
}
