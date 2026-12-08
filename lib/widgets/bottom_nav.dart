import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// A floating, pill-shaped bottom navigation bar.
///
/// It lives in [Scaffold.bottomNavigationBar], so the scaffold still reserves
/// its height and page content is never covered by the bar. The visible pill is
/// inset from the screen edges, uses the active [AppPalette] (so Light and Dark
/// both work), and slides away while the software keyboard is open so it does
/// not sit on top of an open text field.
class BottomNav extends StatelessWidget {
  const BottomNav({super.key, required this.selected, required this.onSelected});

  final int selected;
  final ValueChanged<int> onSelected;

  static const _duration = Duration(milliseconds: 240);
  static const _curve = Curves.easeOutCubic;

  static const _items = [
    (Icons.home_outlined, Icons.home_rounded, 'Home'),
    (Icons.search_rounded, Icons.search_rounded, 'Search'),
    (Icons.bookmark_border_rounded, Icons.bookmark_rounded, 'Watchlist'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    // Hiding the bar while typing keeps the keyboard and the field unobstructed.
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return AnimatedSlide(
      offset: keyboardOpen ? const Offset(0, 1.4) : Offset.zero,
      duration: _duration,
      curve: _curve,
      child: AnimatedOpacity(
        opacity: keyboardOpen ? 0 : 1,
        duration: _duration,
        curve: _curve,
        child: IgnorePointer(
          ignoring: keyboardOpen,
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
              child: DecoratedBox(
                key: const ValueKey('bottom-nav-pill'),
                decoration: BoxDecoration(
                  color: palette.navBackground,
                  borderRadius: const BorderRadius.all(Radius.circular(26)),
                  border: Border.all(color: palette.border),
                  boxShadow: [
                    ...palette.cardShadow,
                    BoxShadow(
                      color: palette.purple.withValues(alpha: 0.18),
                      blurRadius: 22,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Row(
                    children: [
                      for (var i = 0; i < _items.length; i++)
                        Expanded(child: _item(palette, i)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(AppPalette palette, int index) {
    final (outline, filled, label) = _items[index];
    final active = index == selected;
    final color = active ? palette.navActive : palette.navInactive;
    final radius = const BorderRadius.all(Radius.circular(20));

    return Semantics(
      selected: active,
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: () => onSelected(index),
        borderRadius: radius,
        child: AnimatedContainer(
          duration: _duration,
          curve: _curve,
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
          decoration: BoxDecoration(
            color: active ? palette.navPill : Colors.transparent,
            borderRadius: radius,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedScale(
                scale: active ? 1.08 : 1,
                duration: _duration,
                curve: _curve,
                child: Icon(
                  active ? filled : outline,
                  size: 21,
                  color: color,
                ),
              ),
              const SizedBox(height: 3),
              AnimatedDefaultTextStyle(
                duration: _duration,
                curve: _curve,
                style: TextStyle(
                  fontFamily: 'Outfit',
                  fontSize: 11,
                  height: 1.1,
                  color: color,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
