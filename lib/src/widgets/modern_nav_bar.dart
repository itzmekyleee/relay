import 'package:flutter/material.dart';

import '../theme.dart';

/// A modern bottom navigation bar with a floating action button in the center.
/// The FAB toggles the mini-player / fullscreen player overlay.
///
/// Inspired by YouTube's tab bar design:
/// - Dark rounded surface with elevated shadow
/// - Five evenly spaced tab items with icons and labels
/// - A circular floating button centered that opens the player
class ModernNavBar extends StatelessWidget {
  const ModernNavBar({
    super.key,
    required this.index,
    required this.onSelected,
    required this.onOpenPlayer,
  });

  final int index;
  final ValueChanged<int> onSelected;
  final VoidCallback onOpenPlayer;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.border, width: 1),
        ),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(20),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Navigation row
          Container(
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(20),
              ),
            ),
            child: Row(
              children: [
                for (var i = 0; i < _tabs.length; i++)
                  _NavItem(
                    icon: _tabs[i].icon,
                    label: _tabs[i].label,
                    isSelected: index == i,
                    onTap: () => onSelected(i),
                  ),
              ],
            ),
          ),
          // Floating center button that overlays the nav bar
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Center(
              child: _FabNavButton(
                onTap: onOpenPlayer,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static const List<_NavTab> _tabs = [
    _NavTab(icon: Icons.home_rounded, label: 'Home'),
    _NavTab(icon: Icons.music_note_rounded, label: 'Music'),
    _NavTab(icon: Icons.subscriptions_rounded, label: 'Subs'),
    _NavTab(icon: Icons.video_library_rounded, label: 'Library'),
    _NavTab(icon: Icons.person_rounded, label: 'You'),
    _NavTab(icon: Icons.history_rounded, label: 'History'),
  ];
}

class _NavTab {
  const _NavTab({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final activeColor = isSelected ? kAccent : colorScheme.onSurfaceVariant;

    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 2.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: activeColor, size: 22),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  color: activeColor,
                  fontSize: 10,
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

class _FabNavButton extends StatelessWidget {
  const _FabNavButton({
    required this.onTap,
  });

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: colorScheme.primary,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: colorScheme.primary.withValues(alpha: 0.4),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Center(
          child: Icon(
            Icons.play_arrow_rounded,
            color: Colors.white,
            size: 30,
          ),
        ),
      ),
    );
  }
}