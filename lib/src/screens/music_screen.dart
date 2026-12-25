import 'package:flutter/material.dart' hide Page;

import '../../config.dart';
import '../models/video_result.dart';
import '../services/auth_service.dart';
import '../services/playback_controller.dart';
import '../services/youtube_api.dart';
import '../services/youtube_feed.dart';
import '../widgets/feed_list.dart';
import '../widgets/tab_header.dart';
import 'search_sheet.dart';

/// Music tab: trending music, music-only search and continuous "radio"
/// playback — a YouTube-Music-style experience inside Relay.
class MusicScreen extends StatefulWidget {
  const MusicScreen({
    super.key,
    required this.controller,
    required this.auth,
    this.onOpenPlayer,
  });

  final PlaybackController controller;
  final AuthService auth;
  final VoidCallback? onOpenPlayer;

  @override
  State<MusicScreen> createState() => _MusicScreenState();
}

class _MusicScreenState extends State<MusicScreen> {
  Future<Page<VideoResult>> _loadPage({String? pageToken}) async {
    try {
      return YouTubeFeed.mostPopular(
        videoCategoryId: Config.musicCategoryId,
        maxResults: 30,
        token: widget.auth.accessToken,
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
            title: 'Music',
            leading: Icons.music_note_rounded,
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
              emptyTitle: 'No music found',
              emptySubtitle: 'Pull down to refresh, or search for a song.',
            ),
          ),
        ],
      ),
    );
  }
}