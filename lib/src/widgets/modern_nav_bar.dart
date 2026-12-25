import 'package:flutter/material.dart';

import '../theme.dart';

/// A compact, custom bottom navigation bar with an animated sliding pill and a
/// travelling top divider. Replaces the Material 3 [NavigationBar].
class ModernNavBar extends StatelessWidget {
  const ModernNavBar({
    super.key,
    required this.index,
    required this.onSelected,
  });

  final int index;
  final ValueChanged<int> onSelected;

  static const List<(IconData, IconData, String)> _items = [
    (Icons.home_rounded, Icons.home_rounded, 'Home'),
    (Icons.music_note_rounded, Icons.music_note_rounded, 'Music'),
    (Icons.subscriptions_rounded, Icons.subscriptions_rounded, 'Subs'),
    (Icons.video_library_rounded, Icons.video_library_rounded, 'Library'),
    (Icons.person_rounded, Icons.person_rounded, 'You'),
  ];

  @override
  Widget build(BuildContext context) {
    final count = _items.length;
    return Container(
      height: 56,
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: const Border(top: BorderSide(color: AppColors.border)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 12,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final itemWidth = width / count;
          const indicatorWidth = 22.0;
          // Centered over the selected item.
          final indicatorLeft =
              itemWidth * index + (itemWidth - indicatorWidth) / 2;
          final pillWidth = itemWidth * 0.78;
          final pillLeft = itemWidth / 2 - pillWidth / 2 + itemWidth * index;
          const pillHeight = 42.0;
          final pillTop = (56 - pillHeight) / 2;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
                left: indicatorLeft,
                top: 2,
                child: Container(
                  width: indicatorWidth,
                  height: 2,
                  decoration: BoxDecoration(
                    color: kAccent,
                    borderRadius: BorderRadius.circular(BorderRadiusRadius.small),
                  ),
                ),
              ),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
                left: pillLeft,
                top: pillTop,
                child: Container(
                  width: pillWidth,
                  height: pillHeight,
                  decoration: BoxDecoration(
                    color: kAccent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(BorderRadiusRadius.pill),
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < count; i++)
                    Expanded(
                      child: _NavItem(
                        icon: _items[i].$1,
                        selectedIcon: _items[i].$2,
                        label: _items[i].$3,
                        selected: i == index,
                        onTap: () => onSelected(i),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? kAccent : AppColors.textFaint;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _BounceIcon(
            active: selected,
            icon: selected ? selectedIcon : icon,
            color: color,
          ),
          const SizedBox(height: 4),
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            style: TextStyle(
              fontSize: 10,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? Colors.white : AppColors.textSecondary,
            ),
            child: Text(label),
          ),
        ],
      ),
    );
  }
}

/// Plays a one-shot elastic pop when the tab becomes active, while always
/// resting at full size (the old animation controller reset to scale 0,
/// which made every inactive icon invisible).
class _BounceIcon extends StatelessWidget {
  const _BounceIcon({
    required this.active,
    required this.icon,
    required this.color,
  });

  final bool active;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey(active),
      tween: Tween(begin: 0.6, end: 1.0),
      duration: const Duration(milliseconds: 450),
      curve: Curves.elasticOut,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: Icon(icon, size: 23, color: color),
    );
  }
}