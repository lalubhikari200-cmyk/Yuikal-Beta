import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Poster from the internet, with a plain box while loading or if it fails.
class PosterImage extends StatelessWidget {
  const PosterImage(this.url, {super.key, this.width, this.height, this.radius = 16});

  final String? url;
  final double? width;
  final double? height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final placeholder = ColoredBox(
      color: palette.surface,
      child: Center(child: Icon(Icons.image_outlined, color: palette.violet)),
    );
    final address = url;

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        height: height,
        child: address == null
            ? placeholder
            : Image.network(
                address,
                fit: BoxFit.cover,
                width: width,
                height: height,
                excludeFromSemantics: true,
                frameBuilder: (context, child, frame, loadedNow) =>
                    loadedNow || frame != null ? child : placeholder,
                errorBuilder: (context, error, stack) => placeholder,
              ),
      ),
    );
  }
}
