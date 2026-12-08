import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'search_field.dart';
import 'show_message.dart';

/// App name, tagline, notification button and search bar.
class HomeHeader extends StatelessWidget {
  const HomeHeader({super.key, required this.onSearch});

  final ValueChanged<String> onSearch;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      text: 'YUI',
                      children: [
                        TextSpan(text: 'KAL', style: TextStyle(color: palette.violet)),
                      ],
                    ),
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 5,
                      color: palette.text,
                    ),
                  ),
                  Text(
                    'Your Anime World, Connected.',
                    style: TextStyle(fontSize: 13, color: palette.mutedText),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Notifications',
              onPressed: () => showMessage(context, 'Notifications are coming later'),
              style: IconButton.styleFrom(
                fixedSize: const Size(44, 44),
                backgroundColor: palette.surface,
                side: BorderSide(color: palette.border),
              ),
              icon: Icon(Icons.notifications_none_rounded, size: 22, color: palette.lavender),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SearchField(onSubmitted: onSearch),
      ],
    );
  }
}
