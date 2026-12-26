import 'package:flutter/material.dart' hide Page;

import '../models/video_result.dart';
import '../services/history_service.dart';
import '../services/playback_controller.dart';
import '../services/youtube_api.dart' show Page;
import '../widgets/feed_list.dart';
import '../widgets/tab_header.dart';

/// Local watch history tab — works without a Google account.
/// Every video played inside Relay is recorded locally by [HistoryService].
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({
    super.key,
    required this.controller,
    required this.history,
    this.onOpenPlayer,
  });

  final PlaybackController controller;
  final HistoryService history;
  final VoidCallback? onOpenPlayer;

  Future<Page<VideoResult>> _loadPage({String? pageToken}) async {
    // History is returned as one page; feed it to the list UI.
    final videos = history.entries.map((e) => e.toVideo()).toList();
    return Page(items: videos);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          const TabHeader(
            title: 'History',
            leading: Icons.history_rounded,
          ),
          Expanded(
            child: FeedList(
              loadPage: _loadPage,
              controller: controller,
              onOpenPlayer: onOpenPlayer,
              emptyIcon: Icons.history_rounded,
              emptyTitle: 'No history yet',
              emptySubtitle:
                  'Videos you play in Relay will appear here. '
                  'This works without signing in.',
            ),
          ),
        ],
      ),
    );
  }
}