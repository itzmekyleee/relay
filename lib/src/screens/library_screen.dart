import 'package:flutter/material.dart';

import '../models/video_result.dart';
import '../services/auth_service.dart';
import '../services/history_service.dart';
import '../services/playback_controller.dart';
import '../services/youtube_feed.dart';
import '../widgets/status_views.dart';
import '../widgets/tab_header.dart';
import 'video_list_screen.dart';

/// Library tab: entry points for History, Liked videos, Playlists and
/// Watch Later.
class LibraryScreen extends StatelessWidget {
  const LibraryScreen({
    super.key,
    required this.controller,
    required this.auth,
    required this.history,
  });

  final PlaybackController controller;
  final AuthService auth;
  final HistoryService history;

  Future<List<VideoResult>> _historyVideos() async =>
      history.entries.map((e) => e.toVideo()).toList();

  void _openHistory(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VideoListScreen(
          title: 'Watch history',
          load: _historyVideos,
          controller: controller,
          shuffle: true,
          shuffleLabel: 'Shuffle history',
          emptyTitle: 'No history yet',
          emptySubtitle: 'Videos you play in Relay will appear here.',
        ),
      ),
    );
  }

  void _openLiked(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VideoListScreen(
          title: 'Liked videos',
          load: () => YouTubeFeed.likedVideos(token: auth.accessToken!),
          controller: controller,
          shuffle: true,
          shuffleLabel: 'Shuffle liked',
        ),
      ),
    );
  }

  void _openWatchLater(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VideoListScreen(
          title: 'Watch Later',
          load: () => YouTubeFeed.watchLater(token: auth.accessToken!),
          controller: controller,
          shuffle: true,
          shuffleLabel: 'Shuffle',
        ),
      ),
    );
  }

  void _openPlaylists(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            _PlaylistsScreen(controller: controller, token: auth.accessToken!),
      ),
    );
  }

  /// Runs [action] after ensuring the user is signed in.
  Future<void> _requireSignIn(BuildContext context, VoidCallback action) async {
    if (auth.isSignedIn) {
      action();
      return;
    }
    try {
      await auth.signIn();
      if (context.mounted && auth.isSignedIn) action();
    } on AuthException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sign-in failed. Please try again.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          const TabHeader(
            title: 'Library',
            leading: Icons.video_library_rounded,
          ),
          Expanded(
            child: AnimatedBuilder(
              animation: Listenable.merge([history, auth]),
              builder: (context, _) => ListView(
                padding: const EdgeInsets.symmetric(vertical: 4),
                children: [
                  _MenuTile(
                    icon: Icons.history_rounded,
                    title: 'Watch history',
                    subtitle:
                        '${history.length} ${history.length == 1 ? 'video' : 'videos'} in this app',
                    onTap: () => _openHistory(context),
                  ),
                  _MenuTile(
                    icon: Icons.thumb_up_alt_outlined,
                    title: 'Liked videos',
                    subtitle: auth.isSignedIn
                        ? 'From your Google account'
                        : 'Requires Google sign-in',
                    onTap: () =>
                        _requireSignIn(context, () => _openLiked(context)),
                  ),
                  _MenuTile(
                    icon: Icons.queue_music_rounded,
                    title: 'Playlists',
                    subtitle: auth.isSignedIn
                        ? 'From your Google account'
                        : 'Requires Google sign-in',
                    onTap: () =>
                        _requireSignIn(context, () => _openPlaylists(context)),
                  ),
                  _MenuTile(
                    icon: Icons.watch_later_outlined,
                    title: 'Watch Later',
                    subtitle: auth.isSignedIn
                        ? 'From your Google account'
                        : 'Requires Google sign-in',
                    onTap: () =>
                        _requireSignIn(context, () => _openWatchLater(context)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white70),
      ),
      title: Text(
        title,
        style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: const TextStyle(color: Colors.white38, fontSize: 12.5),
            ),
      trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white38),
      onTap: onTap,
    );
  }
}

class _PlaylistsScreen extends StatefulWidget {
  const _PlaylistsScreen({required this.controller, required this.token});

  final PlaybackController controller;
  final String token;

  @override
  State<_PlaylistsScreen> createState() => _PlaylistsScreenState();
}

class _PlaylistsScreenState extends State<_PlaylistsScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Playlists'), centerTitle: false),
      body: FutureBuilder(
        future: YouTubeFeed.myPlaylists(token: widget.token),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return ErrorView(message: snapshot.error.toString());
          }
          final playlists = snapshot.data ?? const [];
          if (playlists.isEmpty) {
            return const EmptyView(
              icon: Icons.queue_music_rounded,
              title: 'No playlists yet',
              subtitle: 'Playlists you create on YouTube will appear here.',
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.only(bottom: 16),
            itemCount: playlists.length,
            itemBuilder: (context, index) {
              final p = playlists[index];
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    p.thumbnailUrl,
                    width: 68,
                    height: 44,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      width: 68,
                      height: 44,
                      color: const Color(0xFF2A2A2A),
                      child: const Icon(
                        Icons.queue_music_rounded,
                        color: Colors.white24,
                      ),
                    ),
                  ),
                ),
                title: Text(
                  p.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: p.itemCount != null
                    ? Text(
                        '${p.itemCount} videos',
                        style: const TextStyle(color: Colors.white38),
                      )
                    : null,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => VideoListScreen(
                        title: p.title,
                        load: () => YouTubeFeed.playlistVideos(
                          playlistId: p.id,
                          token: widget.token,
                          maxResults: 100,
                        ),
                        controller: widget.controller,
                        shuffle: true,
                        shuffleLabel: 'Shuffle playlist',
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
