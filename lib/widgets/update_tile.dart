import 'package:material_ui/material_ui.dart';

import '../models/anime.dart';
import '../theme.dart';
import 'poster_image.dart';
import 'press_card.dart';
/// One line in "Recently Updated" and in search results.
class UpdateTile extends StatelessWidget {
  const UpdateTile(
    this.anime, {
    super.key,
    required this.subtitle,
    required this.onOpen,
  });

  final Anime anime;
  final String subtitle;
  final ValueChanged<Anime> onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return PressCard(
      onTap: () => onOpen(anime),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: palette.cardBorder),
          boxShadow: palette.cardShadow,
        ),
        child: Row(
          children: [
            PosterImage(anime.imageUrl, width: 56, height: 68, radius: 12),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    anime.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(subtitle, style: TextStyle(fontSize: 12, color: palette.mutedText)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
