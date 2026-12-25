import 'dart:async';

import 'package:flutter/material.dart';

import '../services/playback_controller.dart';
import '../theme.dart';
import '../utils/format.dart';

/// Fully custom, app-style controls rendered directly on top of the native
/// video surface (no YouTube web chrome at all).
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
  bool _buffering = false;
  Timer? _hideTimer;
  double? _dragValue;
  Duration _duration = Duration.zero;
  StreamSubscription<Duration>? _durationSub;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<bool>? _bufferingSub;

  @override
  void initState() {
    super.initState();
    _duration = widget.player.engine.state.duration;
    _durationSub = widget.player.engine.stream.duration.listen((d) {
      if (mounted && d != _duration) setState(() => _duration = d);
    });
    _playingSub = widget.player.engine.stream.playing.listen((_) {
      if (mounted) setState(() {});
    });
    _bufferingSub = widget.player.engine.stream.buffering.listen((b) {
      if (mounted) setState(() {
        _buffering = b;
      });
    });
    _scheduleHide();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _durationSub?.cancel();
    _playingSub?.cancel();
    _bufferingSub?.cancel();
    super.dispose();
  }

  @override

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      if (widget.player.engine.state.playing && _dragValue == null) {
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

  double _posFraction(Duration pos) {
    if (_duration.inMilliseconds <= 0) return 0;
    return (pos.inMilliseconds / _duration.inMilliseconds).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Duration>(
      stream: widget.player.engine.stream.position,
      builder: (context, snapshot) {
        final position = snapshot.data ?? Duration.zero;
        final shownFraction = _dragValue ?? _posFraction(position);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _toggle,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (_visible) ...[
                _bottomGradient(),
                if (_buffering && widget.player.engine.state.playing)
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
                            widget.player.playPrevious();
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      _SkipButton(
                        icon: Icons.replay_10_rounded,
                        onTap: () {
                          _interact();
                          widget.player.seekBy(const Duration(seconds: -10));
                        },
                      ),
                      const SizedBox(width: 8),
                      _PlayPauseButton(
                        playing: widget.player.engine.state.playing,
                        onTap: () {
                          _interact();
                          widget.player.togglePlay();
                        },
                      ),
                      const SizedBox(width: 8),
                      _SkipButton(
                        icon: Icons.forward_10_rounded,
                        onTap: () {
                          _interact();
                          widget.player.seekBy(const Duration(seconds: 10));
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
                            widget.player.playNext();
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
                    position: _dragValue == null
                        ? position
                        : Duration(
                            seconds: (_dragValue! * _duration.inSeconds).round(),
                          ),
                    duration: _duration,
                    isFullscreen: widget.isFullscreen,
                    player: widget.player,
                    onChanged: _duration.inSeconds <= 0
                        ? null
                        : (v) {
                            _interact();
                            setState(() => _dragValue = v);
                          },
                    onChangeEnd: _duration.inSeconds <= 0
                        ? null
                        : (v) {
                            setState(() => _dragValue = null);
                            widget.player.seekTo(
                              Duration(
                                seconds: (v * _duration.inSeconds).round(),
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
  double _volume = 1.0;
  double _lastVolume = 1.0;
  bool _muted = false;

  @override
  void initState() {
    super.initState();
    _volume = (widget.player.engine.state.volume / 100).clamp(0.0, 1.0);
  }

  void _toggleMute() {
    setState(() {
      _muted = !_muted;
      if (_muted) {
        _lastVolume = _volume;
        widget.player.setVolume(0);
      } else {
        _volume = _lastVolume;
        widget.player.setVolume(_lastVolume * 100);
      }
    });
  }

  IconData get _muteIcon {
    if (_muted || _volume == 0) return Icons.volume_off_rounded;
    if (_volume < 0.5) return Icons.volume_down_rounded;
    return Icons.volume_up_rounded;
  }

  String get _qualityLabel {
    final q = widget.player.currentQuality;
    return q?.label.toUpperCase() ?? 'AUTO';
  }

  void _showQualitySheet() {
    final player = widget.player;
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => AnimatedBuilder(
        animation: player,
        builder: (context, _) {
          final options = player.availableQualities;
          final active = player.currentQuality;
          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 14, 16, 4),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Quality',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.auto_awesome_rounded),
                  title: const Text('Auto (best available)'),
                  selected: player.preferredQualityHeight == 0,
                  trailing: player.preferredQualityHeight == 0
                      ? const Icon(Icons.check_rounded, color: kAccent)
                      : null,
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    player.useBestQuality();
                  },
                ),
                for (final o in options)
                  ListTile(
                    leading: Icon(
                      o.hasSeparateAudio
                          ? Icons.high_quality_rounded
                          : Icons.sd_card_rounded,
                    ),
                    title: Text(o.label),
                    subtitle: o.hasSeparateAudio ? const Text('HD') : null,
                    selected:
                        active != null && o.height == active.height,
                    trailing:
                        active != null && o.height == active.height
                            ? const Icon(Icons.check_rounded, color: kAccent)
                            : null,
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      player.chooseQuality(o);
                    },
                  ),
                const SizedBox(height: 6),
              ],
            ),
          );
        },
      ),
    );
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
          GestureDetector(
            onTap: _showQualitySheet,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: Colors.white24),
              ),
              child: Text(
                _qualityLabel,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.3,
                ),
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
