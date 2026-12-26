import 'dart:async';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../models/video_result.dart';
import '../services/playback_controller.dart';
import '../theme.dart';
import '../utils/format.dart';
import 'player_controls.dart';

/// The full expanded player overlay. Videos are played by the official
/// YouTube IFrame player, overlaid with our own custom controls, a
/// YouTube-style like/channel row, and a Related videos list below it.
class PlayerOverlay extends StatefulWidget {
  const PlayerOverlay({
    super.key,
    required this.controller,
    required this.onClose,
    required this.onToggleFullscreen,
    this.fullscreen = false,
  });

  final PlaybackController controller;
  final VoidCallback onClose;
  final VoidCallback onToggleFullscreen;
  final bool fullscreen;

  @override
  State<PlayerOverlay> createState() => _PlayerOverlayState();
}

class _PlayerOverlayState extends State<PlayerOverlay> {
  bool _liked = false;
  bool _subscribed = false;

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final fullscreen = widget.fullscreen;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final videoHeight = fullscreen
                ? constraints.maxHeight
                : ((width - 24).clamp(0.0, double.infinity)) * 9 / 16;
            return ColoredBox(
              color: fullscreen ? Colors.black : AppColors.background,
              child: Column(
                children: [
                  // Keep the slot stable so the player widget below is never
                  // remounted when toggling fullscreen.
                  Visibility(
                    visible: !fullscreen,
                    child: _TopBar(
                      controller: controller,
                      onClose: widget.onClose,
                    ),
                  ),
                  SizedBox(
                    height: videoHeight,
                    child: PlayerSurface(
                      controller: controller,
                      fullscreen: fullscreen,
                      onToggleFullscreen: widget.onToggleFullscreen,
                    ),
                  ),
                  if (!fullscreen) ...[
                    const SizedBox(height: 6),
                    _NowPlaying(controller: controller),
                    _ActionRow(
                      controller: controller,
                      liked: _liked,
                      subscribed: _subscribed,
                      onToggleLike: () => setState(() => _liked = !_liked),
                      onToggleSubscribe: () =>
                          setState(() => _subscribed = !_subscribed),
                    ),
                    const Divider(height: 1),
                    Expanded(child: _RelatedSection(controller: controller)),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// The YouTube player surface with our custom controls drawn on top.
class PlayerSurface extends StatelessWidget {
  const PlayerSurface({
    super.key,
    required this.controller,
    required this.onToggleFullscreen,
    this.fullscreen = false,
  });

  final PlaybackController controller;
  final VoidCallback onToggleFullscreen;
  final bool fullscreen;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final hasNext = controller.hasNext;
        final hasPrev = controller.hasPrevious;
        final error = controller.error;
        return ColoredBox(
          color: fullscreen ? Colors.black : Colors.transparent,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: fullscreen ? 0 : 12),
            child: Center(
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: ClipRRect(
                  borderRadius:
                      fullscreen ? BorderRadius.zero : BorderRadius.circular(14),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(
                        color: Colors.black,
                        child: _YoutubeWebView(player: controller),
                      ),
                      PlayerControls(
                        player: controller,
                        isFullscreen: fullscreen,
                        canPrevious: hasPrev,
                        canNext: hasNext,
                        onToggleFullscreen: onToggleFullscreen,
                      ),
                      if (error != null)
                        _PlaybackError(
                          message: error,
                          onRetry: controller.retry,
                          onNext: hasNext ? controller.playNext : null,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.controller, required this.onClose});

  final PlaybackController controller;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final title = controller.current?.title ?? '';
        return SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 4, 2),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 30),
                  tooltip: 'Minimize',
                  onPressed: onClose,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _NowPlaying extends StatelessWidget {
  const _NowPlaying({required this.controller});
  final PlaybackController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final current = controller.current;
        if (current == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
          child: Text(
            current.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              height: 1.2,
            ),
          ),
        );
      },
    );
  }
}

/// Like / dislike plus the channel row with a Subscribe button — the action
/// row you see under a video on YouTube.
class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.controller,
    required this.liked,
    required this.subscribed,
    required this.onToggleLike,
    required this.onToggleSubscribe,
  });

  final PlaybackController controller;
  final bool liked;
  final bool subscribed;
  final VoidCallback onToggleLike;
  final VoidCallback onToggleSubscribe;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final current = controller.current;
        if (current == null) return const SizedBox.shrink();
        final initial = current.channelName.isNotEmpty
            ? current.channelName[0].toUpperCase()
            : '?';
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 2),
          child: Row(
            children: [
              _LikeButton(liked: liked, onTap: onToggleLike),
              const SizedBox(width: 4),
              const Icon(Icons.thumb_down_outlined, size: 22, color: AppColors.textSecondary),
              const SizedBox(width: 10),
              const Icon(Icons.share_rounded, size: 22, color: AppColors.textSecondary),
              const SizedBox(width: 6),
              const Icon(Icons.download_outlined, size: 22, color: AppColors.textSecondary),
              const Spacer(),
              CircleAvatar(
                radius: 14,
                backgroundColor: const Color(0xFF2A2A2A),
                child: Text(
                  initial,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.white70,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  current.channelName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 10),
              _SubscribeButton(subscribed: subscribed, onTap: onToggleSubscribe),
            ],
          ),
        );
      },
    );
  }
}

class _LikeButton extends StatelessWidget {
  const _LikeButton({required this.liked, required this.onTap});

  final bool liked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      tooltip: liked ? 'Unlike' : 'Like',
      icon: Icon(
        liked ? Icons.thumb_up_rounded : Icons.thumb_up_outlined,
        size: 22,
        color: liked ? kAccent : AppColors.textSecondary,
      ),
    );
  }
}

class _SubscribeButton extends StatelessWidget {
  const _SubscribeButton({required this.subscribed, required this.onTap});

  final bool subscribed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: subscribed ? AppColors.textSecondary : kAccent,
        textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        padding: const EdgeInsets.symmetric(horizontal: 10),
      ),
      child: Text(subscribed ? 'SUBSCRIBED' : 'SUBSCRIBE'),
    );
  }
}

/// Related videos for what's playing, shown below the video info like on
/// YouTube. Everything already watched this session is filtered out, and
/// tapping a row plays it immediately.
class _RelatedSection extends StatelessWidget {
  const _RelatedSection({required this.controller});

  final PlaybackController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final items = controller.related;
        return Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 6, 16, 2),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Related',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
              ),
            ),
            if (controller.relatedLoading && items.isEmpty)
              const Expanded(
                child: Center(
                  child: SizedBox(
                    width: 26,
                    height: 26,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                ),
              )
            else if (items.isEmpty)
              const Expanded(
                child: Center(
                  child: Text(
                    'No related videos found.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textFaint,
                      fontSize: 13.5,
                    ),
                  ),
                ),
              )
            else
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.only(top: 2, bottom: 16),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final v = items[index];
                    return _RelatedTile(
                      video: v,
                      isCurrent: v.videoId == controller.current?.videoId,
                      onTap: () => controller.playRelated(v),
                    );
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}

/// A YouTube-sized related video row: large 160x90 thumbnail with a duration
/// badge, two-line title, and channel line underneath.
class _RelatedTile extends StatelessWidget {
  const _RelatedTile({
    required this.video,
    required this.isCurrent,
    required this.onTap,
  });

  final VideoResult video;
  final bool isCurrent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: SizedBox(
                width: 160,
                height: 90,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.network(
                      video.thumbnail,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const ColoredBox(
                        color: Color(0xFF2A2A2A),
                        child: Icon(
                          Icons.music_video_rounded,
                          color: Colors.white24,
                        ),
                      ),
                    ),
                    if (video.duration != null && !isCurrent)
                      Positioned(
                        right: 5,
                        bottom: 5,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.8),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            formatDuration(video.duration!),
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    if (isCurrent)
                      Container(
                        color: Colors.black.withValues(alpha: 0.55),
                        child: const Icon(
                          Icons.graphic_eq_rounded,
                          color: kAccent,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    video.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight:
                          isCurrent ? FontWeight.w700 : FontWeight.w600,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    video.channelName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hosts the YouTube IFrame WebView directly in our own [Stack] so the custom
/// controls and error UI are painted above it (the package's mobile
/// [YoutubePlayer] renders its WebView in a separate overlay portal).
class _YoutubeWebView extends StatefulWidget {
  const _YoutubeWebView({required this.player});

  final PlaybackController player;

  @override
  State<_YoutubeWebView> createState() => _YoutubeWebViewState();
}

class _YoutubeWebViewState extends State<_YoutubeWebView> {
  @override
  void initState() {
    super.initState();
    unawaited(widget.player.ensurePlayerInitialized());
    unawaited(
      widget.player.youtube.webViewController
          .setBackgroundColor(Colors.black)
          .catchError((Object _) {}),
    );
  }

  @override
  Widget build(BuildContext context) {
    return WebViewWidget(
      controller: widget.player.youtube.webViewController,
    );
  }
}

class _PlaybackError extends StatelessWidget {
  const _PlaybackError({
    required this.message,
    required this.onRetry,
    this.onNext,
  });

  final String message;
  final VoidCallback onRetry;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black.withValues(alpha: 0.65),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline_rounded, size: 42, color: Colors.white70),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              OutlinedButton(
                onPressed: onRetry,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 42),
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white38),
                ),
                child: const Text('Retry'),
              ),
              if (onNext != null) ...[
                const SizedBox(width: 10),
                FilledButton(
                  onPressed: onNext,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 42),
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                  ),
                  child: const Text('Next video'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}