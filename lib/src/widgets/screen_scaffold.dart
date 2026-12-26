import 'package:flutter/material.dart';

import 'tab_header.dart';

/// A shared scaffold wrapper that gives every screen a consistent YouTube-style
/// appearance:
/// - Dark surface background
/// - Consistent top padding
/// - [TabHeader] with a trailing button slot for search/actions
/// - SafeArea insets handled automatically
class ScreenScaffold extends StatelessWidget {
  const ScreenScaffold({
    super.key,
    required this.title,
    required this.leadingIcon,
    required this.child,
    this.trailing,
  });

  final String title;
  final IconData leadingIcon;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          TabHeader(
            title: title,
            leading: leadingIcon,
            trailing: trailing,
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}