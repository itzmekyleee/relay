import 'dart:async';

import 'package:flutter/material.dart';

import '../services/playback_controller.dart';
import '../theme.dart';
import '../utils/format.dart';

/// Fully custom, app-style controls rendered on top of the YouTube player.
///
/// Taps on the video toggle the controls; they auto-hide while playing.
class PlayerControls extends StatefulWidget {
  const PlayerControls({
    super.key,
    required this.player,
    this.isFullscreen = false,
    this.canPrevious = false,
    this.canNext = false,
    this.onToggleFullscreen,
  });

  final PlaybackController player;
  final bool isFullscreen;
  final bool canPrevious;
  final bool canNext;
  final VoidCallback? onToggleFullscreen;

  @override
  State<PlayerControls> createState() => _PlayerControlsState();
}

class _PlayerControlsState extends State<PlayerControls> {
  bool _visible = true;
  Timer? _hideTimer;
  double? _dragValue;

  @override
  void initState() {
    super.initState();
    _scheduleHide();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      if (widget.player.isPlaying && _dragValue == null) {
        setState(() => _visible = false);
      }
    });
  }

  void _toggle() {
    setState(() {
      _visible = !_visible;
      if (_visible) _scheduleHide();
    });
  }

  void _interact() {
    if (!_visible) setState(() => _visible = true);
    _scheduleHide();
  }

  double _posFraction(Duration pos, Duration duration) {
    if (duration.inMilliseconds <= 0) return 0;
    return (pos.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.player,
      builder: (context, _) {
        final player = widget.player;
        final duration = player.duration;
        final playing = player.isPlaying;
        final buffering = player.isBuffering || player.isLoading;
        return StreamBuilder<Duration>(
          stream: player.positionStream,
          initialData: player.position,
          builder: (context, snapshot) {
            final position = snapshot.data ?? player.position;
            final shownFraction =
                _dragValue ?? _posFraction(position, duration);
            final displayedPosition = _dragValue == null
                ? position
                : Duration(
                    seconds: (_dragValue! * duration.inSeconds).round(),
                  );
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _toggle,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (_visible) ...[
                    _bottomGradient(),
                    if (buffering)
                      const Center(
                        child: SizedBox(
                          width: 40,
                          height: 40,
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    // Fixed-size prev/next slots keep the play/pause button dead
                    // center even when one of them is unavailable.
                    Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _ControlSlot(
                            show: widget.canPrevious,
                            child: _GlassButton(
                              icon: Icons.skip_previous_rounded,
                              size: 30,
                              onTap: () {
                                _interact();
                                player.playPrevious();
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          _SkipButton(
                            icon: Icons.replay_10_rounded,
                            onTap: () {
                              _interact();
                              player.seekBy(const Duration(seconds: -10));
                            },
                          ),
                          const SizedBox(width: 8),
                          _PlayPauseButton(
                            playing: playing,
                            onTap: () {
                              _interact();
                              player.togglePlay();
                            },
                          ),
                          const SizedBox(width: 8),
                          _SkipButton(
                            icon: Icons.forward_10_rounded,
                            onTap: () {
                              _interact();
                              player.seekBy(const Duration(seconds: 10));
                            },
                          ),
                          const SizedBox(width: 12),
                          _ControlSlot(
                            show: widget.canNext,
                            child: _GlassButton(
                              icon: Icons.skip_next_rounded,
                              size: 30,
                              onTap: () {
                                _interact();
                                player.playNext();
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: _SeekRow(
                        value: shownFraction,
                        position: displayedPosition,
                        duration: duration,
                        isFullscreen: widget.isFullscreen,
                        player: player,
                        onChanged: duration.inSeconds <= 0
                            ? null
                            : (v) {
                                _interact();
                                setState(() => _dragValue = v);
                              },
                        onChangeEnd: duration.inSeconds <= 0
                            ? null
                            : (v) {
                                setState(() => _dragValue = null);
                                player.seekTo(
                                  Duration(
                                    seconds: (v * duration.inSeconds).round(),
                                  ),
                                );
                                _scheduleHide();
                              },
                        onToggleFullscreen: widget.onToggleFullscreen,
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _bottomGradient() {
    return const Align(
      alignment: Alignment.bottomCenter,
      child: SizedBox(
        height: 96,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Colors.black54],
            ),
          ),
        ),
      ),
    );
  }
}

/// Reserves the exact space of a [_GlassButton] so the center row stays
/// symmetric when a button is hidden.
class _ControlSlot extends StatelessWidget {
  const _ControlSlot({required this.show, required this.child});

  final bool show;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(width: 46, height: 46, child: show ? child : null);
  }
}

class _PlayPauseButton extends StatelessWidget {
  const _PlayPauseButton({required this.playing, required this.onTap});

  final bool playing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 66,
        height: 66,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.45),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white24),
        ),
        child: Icon(
          playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
          color: Colors.white,
          size: 42,
        ),
      ),
    );
  }
}

class _GlassButton extends StatelessWidget {
  const _GlassButton({
    required this.icon,
    required this.size,
    required this.onTap,
  });

  final IconData icon;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.45),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white24),
        ),
        child: Icon(icon, color: Colors.white, size: size),
      ),
    );
  }
}

class _SkipButton extends StatelessWidget {
  const _SkipButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.25),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: 32),
      ),
    );
  }
}

class _SeekRow extends StatefulWidget {
  const _SeekRow({
    required this.value,
    required this.position,
    required this.duration,
    required this.isFullscreen,
    required this.player,
    required this.onChanged,
    required this.onChangeEnd,
    required this.onToggleFullscreen,
  });

  final double value;
  final Duration position;
  final Duration duration;
  final bool isFullscreen;
  final PlaybackController player;
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeEnd;
  final VoidCallback? onToggleFullscreen;

  @override
  State<_SeekRow> createState() => _SeekRowState();
}

class _SeekRowState extends State<_SeekRow> {
  bool _muted = false;
  double _lastVolume = 100;

  void _toggleMute() {
    setState(() {
      _muted = !_muted;
      if (_muted) {
        _lastVolume = widget.player.volume;
        widget.player.setVolume(0);
      } else {
        widget.player.setVolume(_lastVolume > 0 ? _lastVolume : 100);
      }
    });
  }

  IconData get _muteIcon {
    if (_muted || widget.player.volume <= 0) return Icons.volume_off_rounded;
    if (widget.player.volume < 50) return Icons.volume_down_rounded;
    return Icons.volume_up_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final isFullscreen = widget.isFullscreen;
    final onToggleFullscreen = widget.onToggleFullscreen;
    final timeStyle = TextStyle(
      color: Colors.white,
      fontSize: isFullscreen ? 13 : 12,
      shadows: const [Shadow(blurRadius: 4, color: Colors.black87)],
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(12, 6, 8, isFullscreen ? 10 : 6),
      child: Row(
        children: [
          SizedBox(
            width: isFullscreen ? 44 : 40,
            child: Text(
              formatDuration(widget.position),
              style: timeStyle,
            ),
          ),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 4,
                activeTrackColor: kAccent,
                inactiveTrackColor: Colors.white38,
                thumbColor: Colors.white,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 13),
              ),
              child: Slider(
                value: widget.value,
                onChanged: widget.onChanged,
                onChangeEnd: widget.onChangeEnd,
              ),
            ),
          ),
          SizedBox(
            width: isFullscreen ? 44 : 40,
            child: Text(
              formatDuration(widget.duration),
              textAlign: TextAlign.right,
              style: timeStyle,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: Colors.white24),
            ),
            child: Text(
              widget.player.qualityLabel,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
              ),
            ),
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: _toggleMute,
            child: Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.45),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white24),
              ),
              child: Icon(_muteIcon, color: Colors.white, size: 18),
            ),
          ),
          const SizedBox(width: 4),
          if (onToggleFullscreen != null)
            GestureDetector(
              onTap: onToggleFullscreen,
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.45),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white24),
                ),
                child: Icon(
                  isFullscreen
                      ? Icons.fullscreen_exit_rounded
                      : Icons.fullscreen_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
