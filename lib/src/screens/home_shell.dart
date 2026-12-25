import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../services/auth_service.dart';
import '../services/history_service.dart';
import '../services/playback_controller.dart';
import '../widgets/mini_player_bar.dart';
import '../widgets/modern_nav_bar.dart';
import '../widgets/player_controls.dart';
import '../widgets/player_overlay.dart';
import 'home_screen.dart';
import 'library_screen.dart';
import 'music_screen.dart';
import 'profile_screen.dart';
import 'subscriptions_screen.dart';

/// Top-level app shell: owns the shared services, hosts the 5 tabs in an
/// [IndexedStack] (so state is preserved) and slides the full player overlay
/// up from the bottom. A single media_kit [VideoController] is owned here and
/// mounted in exactly one place at a time (inline overlay, or the fullscreen
/// view), so video rendering always works.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, this.history, this.auth, this.player});

  final HistoryService? history;
  final AuthService? auth;
  final PlaybackController? player;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late final HistoryService _history;
  late final AuthService _auth;
  late final PlaybackController _player;
  late final VideoController _videoController;
  late final List<Widget> _screens;
  int _tab = 0;
  bool _playerOpen = false;
  bool _fullscreen = false;

  @override
  void initState() {
    super.initState();
    _history = widget.history ?? HistoryService();
    _history.load();
    _auth = widget.auth ?? AuthService();
    _auth.init();
    _player = widget.player ?? PlaybackController(history: _history);
    _videoController = VideoController(_player.engine);
    _screens = [
      HomeScreen(
        controller: _player,
        auth: _auth,
        onOpenPlayer: () => setState(() => _playerOpen = true),
      ),
      MusicScreen(
        controller: _player,
        auth: _auth,
        onOpenPlayer: () => setState(() => _playerOpen = true),
      ),
      SubscriptionsScreen(
        controller: _player,
        auth: _auth,
        onOpenPlayer: () => setState(() => _playerOpen = true),
      ),
      LibraryScreen(controller: _player, auth: _auth, history: _history),
      ProfileScreen(controller: _player, auth: _auth, history: _history),
    ];
  }

  @override
  void dispose() {
    _exitFullscreenSilently();
    if (widget.player == null) _player.dispose();
    if (widget.auth == null) _auth.dispose();
    if (widget.history == null) _history.dispose();
    super.dispose();
  }

  void _toggleFullscreen() {
    if (_fullscreen) {
      _exitFullscreen();
    } else {
      _enterFullscreen();
    }
  }

  Future<void> _enterFullscreen() async {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    if (mounted) setState(() => _fullscreen = true);
  }

  Future<void> _exitFullscreen() async {
    await _exitFullscreenSilently();
    if (mounted) setState(() => _fullscreen = false);
  }

  Future<void> _exitFullscreenSilently() async {
    if (!_fullscreen) return;
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_playerOpen && !_fullscreen,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_fullscreen) {
          _exitFullscreen();
        } else if (_playerOpen) {
          setState(() => _playerOpen = false);
        }
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          Scaffold(
            body: Stack(
              fit: StackFit.expand,
              children: [
                Column(
                  children: [
                    Expanded(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          for (var i = 0; i < _screens.length; i++)
                            AnimatedOpacity(
                              opacity: _tab == i ? 1 : 0,
                              duration: const Duration(milliseconds: 240),
                              curve: Curves.easeOutCubic,
                              child: IgnorePointer(
                                ignoring: _tab != i,
                                child: _screens[i],
                              ),
                            ),
                        ],
                      ),
                    ),
                    MiniPlayerBar(
                      controller: _player,
                      onOpen: () => setState(() => _playerOpen = true),
                    ),
                  ],
                ),
                if (!_fullscreen)
                  AnimatedSlide(
                    offset:
                        _playerOpen ? Offset.zero : const Offset(0, 1),
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOutCubic,
                    child: AnimatedOpacity(
                      opacity: _playerOpen ? 1 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: IgnorePointer(
                        ignoring: !_playerOpen,
                        child: PlayerOverlay(
                          controller: _player,
                          videoController: _videoController,
                          onClose: () => setState(() => _playerOpen = false),
                          onToggleFullscreen: _toggleFullscreen,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            bottomNavigationBar: ModernNavBar(
              index: _tab,
              onSelected: (i) => setState(() => _tab = i),
            ),
          ),
          if (_fullscreen)
            FullscreenPlayer(
              controller: _player,
              videoController: _videoController,
              onExit: _toggleFullscreen,
            ),
        ],
      ),
    );
  }
}

/// The immersive fullscreen video view (landscape, system bars hidden). Only
/// mounted while fullscreen, so it is the sole owner of the [VideoController]
/// at that time.
class FullscreenPlayer extends StatelessWidget {
  const FullscreenPlayer({
    super.key,
    required this.controller,
    required this.videoController,
    required this.onExit,
  });

  final PlaybackController controller;
  final VideoController videoController;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black,
      child: SafeArea(
        child: AnimatedBuilder(
          animation: controller,
          builder: (context, _) {
            final hasNext = controller.hasNext;
            final hasPrev = controller.hasPrevious;
            final title = controller.current?.title ?? '';
            return Stack(
              fit: StackFit.expand,
              children: [
                Video(
                  controller: videoController,
                  controls: NoVideoControls,
                  fill: Colors.black,
                ),
                // Dim only behind the title row — a full-screen gradient here
                // banding across the video was causing visible horizontal
                // stripes under the title in landscape.
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 120,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.black54, Colors.transparent],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: Colors.white,
                          size: 34,
                        ),
                        tooltip: 'Exit fullscreen',
                        onPressed: onExit,
                      ),
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                  ),
                ),
                PlayerControls(
                  player: controller,
                  isFullscreen: true,
                  canPrevious: hasPrev,
                  canNext: hasNext,
                  onToggleFullscreen: onExit,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
