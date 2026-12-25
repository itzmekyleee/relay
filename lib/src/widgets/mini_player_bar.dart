import 'package:flutter/material.dart';

import '../services/playback_controller.dart';
import '../theme.dart';

/// The collapsed mini player used above the bottom navigation (and on pushed
/// screens). When [onOpen] is null, the expand chevron is hidden.
class MiniPlayerBar extends StatelessWidget {
  const MiniPlayerBar({super.key, required this.controller, this.onOpen});

  final PlaybackController controller;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final current = controller.current;
        if (current == null) return const SizedBox.shrink();
        return Material(
          color: AppColors.surfaceHigh,
          child: InkWell(
            onTap: onOpen,
            child: Container(
              height: 60,
              padding: const EdgeInsets.fromLTRB(12, 6, 2, 6),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      current.thumbnail,
                      width: 60,
                      height: 40,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        width: 60,
                        height: 40,
                        color: const Color(0xFF2A2A2A),
                        child: const Icon(
                          Icons.music_video_rounded,
                          color: Colors.white24,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          current.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          current.channelName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.skip_previous_rounded, size: 26),
                        onPressed: controller.hasPrevious
                            ? controller.playPrevious
                            : null,
                        tooltip: 'Previous',
                      ),
                      IconButton(
                        icon: Icon(
                          controller.isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 30,
                        ),
                        onPressed: controller.togglePlay,
                      ),
                      IconButton(
                        icon: const Icon(Icons.skip_next_rounded, size: 26),
                        onPressed: controller.playNext,
                        tooltip: 'Next',
                      ),
                      if (onOpen != null) ...[
                        const Icon(
                          Icons.keyboard_arrow_up_rounded,
                          color: AppColors.textFaint,
                        ),
                        const SizedBox(width: 2),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
