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

class _AnimeSectionState extends State<AnimeSection> {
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
    }
  }

  void _retry() {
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
              : const MessageView('Nothing to show right now.'),
    );
  }
}
