import 'package:material_ui/material_ui.dart';

import '../theme.dart';

class BottomNav extends StatelessWidget {
  const BottomNav({super.key, required this.selected, required this.onSelected});

  final int selected;
  final ValueChanged<int> onSelected;

  static const _items = [
    (Icons.home_outlined, 'Home'),
    (Icons.search_rounded, 'Search'),
    (Icons.bookmark_border_rounded, 'Watchlist'),
    (Icons.person_outline_rounded, 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: palette.navBackground,
      shape: Border(top: BorderSide(color: palette.border)),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 78,
          child: Row(
            children: [
              for (var i = 0; i < _items.length; i++)
                Expanded(child: _item(context, palette, i)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _item(BuildContext context, AppPalette palette, int index) {
    final (icon, label) = _items[index];
    final active = index == selected;
    final color = active ? palette.navActive : palette.navInactive;

    return Semantics(
      selected: active,
      button: true,
      child: InkWell(
        onTap: () => onSelected(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
              decoration: BoxDecoration(
                color: active ? palette.navPill : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, size: 22, color: color),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: color,
                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
