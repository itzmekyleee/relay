import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/history_service.dart';
import '../services/playback_controller.dart';
import '../services/youtube_feed.dart';
import '../widgets/sign_in_prompt.dart';
import '../widgets/tab_header.dart';
import 'video_list_screen.dart';

/// You / Profile tab: Google account, sign-in/out, and links to your content.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.controller,
    required this.auth,
    required this.history,
  });

  final PlaybackController controller;
  final AuthService auth;
  final HistoryService history;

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

  void _openHistory(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VideoListScreen(
          title: 'Watch history',
          load: () async => history.entries.map((e) => e.toVideo()).toList(),
          controller: controller,
          shuffle: true,
          shuffleLabel: 'Shuffle history',
          emptyTitle: 'No history yet',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          const TabHeader(title: 'You', leading: Icons.person_rounded),
          Expanded(
            child: AnimatedBuilder(
              animation: auth,
              builder: (context, _) => _buildBody(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (!auth.isSignedIn) {
      return SignInPrompt(
        auth: auth,
        title: 'Connect your Google account',
        message:
            'Sign in to see your subscriptions, liked videos, playlists and '
            'watch later across Relay.',
      );
    }

    final account = auth.account;
    final name = account?.displayName ?? 'Your account';
    final email = account?.email ?? '';

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: const Color(0xFF2A2A2A),
                backgroundImage: account?.photoUrl != null
                    ? NetworkImage(account!.photoUrl!)
                    : null,
                child: account?.photoUrl == null
                    ? const Icon(Icons.person_rounded, color: Colors.white70)
                    : null,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (email.isNotEmpty)
                      Text(
                        email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 13.5,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        _ProfileTile(
          icon: Icons.thumb_up_alt_outlined,
          title: 'Liked videos',
          onTap: () => _openLiked(context),
        ),
        _ProfileTile(
          icon: Icons.watch_later_outlined,
          title: 'Watch Later',
          onTap: () => _openWatchLater(context),
        ),
        _ProfileTile(
          icon: Icons.history_rounded,
          title: 'Watch history',
          subtitle: '${history.length} in this app',
          onTap: () => _openHistory(context),
        ),
        const Divider(height: 24),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Text(
            'Account',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        _ProfileTile(
          icon: Icons.logout_rounded,
          title: 'Sign out',
          onTap: () => auth.signOut(),
        ),
      ],
    );
  }
}

class _ProfileTile extends StatelessWidget {
  const _ProfileTile({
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
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      leading: Icon(icon, color: Colors.white70),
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
