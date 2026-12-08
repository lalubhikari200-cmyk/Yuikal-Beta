import 'package:material_ui/material_ui.dart';

import '../models/anime.dart';
import '../theme.dart';
import 'poster_image.dart';
import 'press_card.dart';
/// Sideways-scrolling row of poster cards.
class AnimeRow extends StatelessWidget {
  const AnimeRow({
    super.key,
    required this.items,
    required this.subtitle,
    required this.onOpen,
    this.subtitleColor,
  });

  final List<Anime> items;
  final String Function(Anime anime) subtitle;
  final ValueChanged<Anime> onOpen;

  /// Defaults to the theme's muted text colour.
  final Color? subtitleColor;

  @override
  Widget build(BuildContext context) {
    final color = subtitleColor ?? context.palette.mutedText;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final anime in items)
            Padding(
              padding: EdgeInsets.only(right: anime == items.last ? 0 : 12),
              child: PressCard(
                onTap: () => onOpen(anime),
                child: SizedBox(
                  width: 128,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      PosterImage(anime.imageUrl, width: 128, height: 176),
                      const SizedBox(height: 6),
                      Text(
                        anime.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                      Text(
                        subtitle(anime),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: color),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
