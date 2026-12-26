import 'package:flutter/material.dart';

import '../theme.dart';

/// A modern floating bottom navigation bar inspired by YouTube's design.
/// Features a rounded rectangular background that lifts slightly when a
/// tab is selected, with a floating action button area in the center.
class ModernNavBar extends StatelessWidget {
  const ModernNavBar({
    super.key,
    required this.index,
    required this.onSelected,
  });

  final int index;
  final ValueChanged<int> onSelected;

  static const List<NavItem> _items = [
    NavItem(
      icon: Icons.home_rounded,
      selectedIcon: Icons.home_rounded,
      label: 'Home',
    ),
    NavItem(
      icon: Icons.music_note_rounded,
      selectedIcon: Icons.music_note_rounded,
      label: 'Music',
    ),
    NavItem(
      icon: Icons.subscriptions_rounded,
      selectedIcon: Icons.subscriptions_rounded,
      label: 'Subs',
    ),
    NavItem(
      icon: Icons.video_library_rounded,
      selectedIcon: Icons.video_library_rounded,
      label: 'Library',
    ),
    NavItem(
      icon: Icons.person_rounded,
      selectedIcon: Icons.person_rounded,
      label: 'You',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    // Determine if the central tab (index 2 - Music) is already selected
    final bool centerIsSelected = index == 2;

    return Container(
      height: 72,
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.border, width: 1),
        ),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(24),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 20,
            offset: const Offset(0, -8),
          ),
        ],
      ),
      child: Row(
        children: [
          const Spacer(flex: 1),
          // Floating action area in center
          // Disable the FAC when the central tab (index 2 - Music) is already selected
          Padding(
            padding: const EdgeInsets.only(left: 4, right: 4),
            child: _FloatingNavCenter(
              onPressed: centerIsSelected ? null : () => onSelected(2),
            ),
          ),
          const Spacer(flex: 1),
          // Navigation items
          Expanded(
            child: Row(
              children: [
                for (var i = 0; i < _items.length; i++)
                  _NavItemModern(
                    item: _items[i],
                    isSelected: index == i,
                    onTap: () => onSelected(i),
                  ),
              ],
            ),
          ),
          const Spacer(flex: 1),
        ],
      ),
    );
  }
}

class _NavItemModern extends StatelessWidget {
  const _NavItemModern({
    required this.item,
    required this.isSelected,
    required this.onTap,
  });

  final NavItem item;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textColor = isSelected ? colorScheme.primary : colorScheme.onSurfaceVariant;
    final iconColor = isSelected ? colorScheme.primary : colorScheme.onSurfaceVariant;

    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 2.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                item.selectedIcon,
                color: iconColor,
                size: 24,
              ),
              const SizedBox(height: 2),
              Text(
                item.label,
                style: TextStyle(
                  color: textColor,
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FloatingNavCenter extends StatelessWidget {
  const _FloatingNavCenter({
    required this.onPressed,
  });

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final backgroundColor = colorScheme.surfaceContainer;

    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: backgroundColor,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Center(
        child: Icon(
          Icons.add_circle_outline,
          color: onPressed != null ? colorScheme.onSurface : colorScheme.onSurfaceVariant,
          size: 28,
        ),
      ),
    );
  }
}

class NavItem {
  const NavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}