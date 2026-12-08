import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'show_message.dart';

class SectionTitle extends StatelessWidget {
  const SectionTitle(
    this.title, {
    super.key,
    this.onSeeAll,
  });

  final String title;

  /// When provided, tapping "See all" invokes this callback instead of
  /// showing the default "coming later" message.
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
            ),
          ),
          TextButton(
            onPressed: onSeeAll ?? () => showMessage(context, '$title list is coming later'),
            style: TextButton.styleFrom(
              foregroundColor: context.palette.link,
              padding: EdgeInsets.zero,
            ),
            child: const Text('See all', style: TextStyle(fontSize: 13)),
          ),
        ],
      ),
    );
  }
}
