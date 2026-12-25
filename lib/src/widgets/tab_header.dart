import 'package:flutter/material.dart';

import '../theme.dart';

/// A slim, single-row header used across all tabs: an optional accent icon
/// chip, the title on one line, and trailing actions. Compact and modern.
class TabHeader extends StatelessWidget {
  const TabHeader({
    super.key,
    required this.title,
    this.leading,
    this.trailing,
  });

  final String title;
  final IconData? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 4),
      child: Row(
        children: [
          if (leading != null) ...[
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: kAccent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(leading, color: kAccent, size: 20),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// A subtle circular, accent-tinted "search" icon button used in headers.
class HeaderSearchButton extends StatelessWidget {
  const HeaderSearchButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: IconButton(
        onPressed: onPressed,
        tooltip: 'Search',
        style: IconButton.styleFrom(
          backgroundColor: kAccent.withValues(alpha: 0.14),
          foregroundColor: kAccent,
        ),
        icon: const Icon(Icons.search_rounded),
      ),
    );
  }
}