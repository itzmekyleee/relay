import 'package:flutter/material.dart';

import '../models/video_result.dart';
import '../services/playback_controller.dart';
import '../widgets/feed_list.dart';
import '../widgets/mini_player_bar.dart';

/// A generic screen that loads a list of videos (used for Liked, Watch Later,
/// playlist items and channel uploads) and plays them through [controller].
/// Shows a mini player at the bottom so playback stays visible and tappable
/// even on these pushed screens.
class VideoListScreen extends StatelessWidget {
  const VideoListScreen({
    super.key,
    required this.title,
    required this.load,
    required this.controller,
    this.shuffle = true,
    this.radio = false,
    this.shuffleLabel = 'Shuffle all',
    this.emptyTitle = 'Nothing here',
    this.emptySubtitle,
  });

  final String title;
  final Future<List<VideoResult>> Function() load;
  final PlaybackController controller;
  final bool shuffle;
  final bool radio;
  final String shuffleLabel;
  final String emptyTitle;
  final String? emptySubtitle;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title), centerTitle: false),
      body: FeedList(
        load: load,
        controller: controller,
        onShuffleAll: (shuffle || radio)
            ? () async {
                final items = await load();
                if (items.isNotEmpty) {
                  controller.playList(
                    items,
                    shuffle: true,
                    radio: radio,
                  );
                }
              }
            : null,
        shuffleLabel: shuffleLabel,
        emptyTitle: emptyTitle,
        emptySubtitle: emptySubtitle,
      ),
      bottomNavigationBar: MiniPlayerBar(controller: controller),
    );
  }
}