import 'package:flutter/material.dart' hide Page;

import '../models/video_result.dart';
import '../services/auth_service.dart';
import '../services/playback_controller.dart';
import '../services/youtube_api.dart';
import '../services/youtube_feed.dart';
import '../widgets/feed_list.dart';
import '../widgets/tab_header.dart';
import 'search_sheet.dart';

/// Home tab: instant trending feed, blended with recent subscription uploads
/// when signed in — no searching required.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.auth,
    this.onOpenPlayer,
  });

  final PlaybackController controller;
  final AuthService auth;
  final VoidCallback? onOpenPlayer;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Future<Page<VideoResult>> _loadPage({String? pageToken}) async {
    final token = widget.auth.accessToken;
    final paged = token != null && token.isNotEmpty && pageToken == null;

    if (paged) {
      try {
        final subs = await YouTubeFeed.latestFromSubscriptions(
          token: token,
          maxResults: 12,
        );
        final pop = await YouTubeFeed.mostPopular(
          maxResults: 22,
          token: token,
        );
        return Page(
          items: [...subs, ...pop.items],
          nextPageToken: pop.nextPageToken,
        );
      } catch (_) {
        // Fall through to trending-only pagination.
      }
    }

    try {
      return YouTubeFeed.mostPopular(
        maxResults: 25,
        token: token,
        pageToken: pageToken,
      );
    } catch (_) {
      return const Page(items: []);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          TabHeader(
            title: 'Home',
            leading: Icons.home_rounded,
            trailing: HeaderSearchButton(
              onPressed: () => showSearchSheet(
                context,
                widget.controller,
                onOpenPlayer: widget.onOpenPlayer,
              ),
            ),
          ),
          Expanded(
            child: FeedList(
              loadPage: _loadPage,
              controller: widget.controller,
              onOpenPlayer: widget.onOpenPlayer,
              emptyTitle: 'Nothing to show yet',
              emptySubtitle: 'Pull down to refresh, or search for something.',
            ),
          ),
        ],
      ),
    );
  }
}