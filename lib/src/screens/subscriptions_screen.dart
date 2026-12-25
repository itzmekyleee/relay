import 'package:flutter/material.dart' hide Page;

import '../models/channel.dart';
import '../models/video_result.dart';
import '../services/auth_service.dart';
import '../services/playback_controller.dart';
import '../services/youtube_api.dart';
import '../services/youtube_feed.dart';
import '../widgets/feed_list.dart';
import '../widgets/sign_in_prompt.dart';
import '../widgets/status_views.dart';
import '../widgets/tab_header.dart';
import 'video_list_screen.dart';

/// Subscriptions tab: the channels you follow (as a row of avatars) plus a
/// feed of the latest uploads from those channels.
class SubscriptionsScreen extends StatefulWidget {
  const SubscriptionsScreen({
    super.key,
    required this.controller,
    required this.auth,
    this.onOpenPlayer,
  });

  final PlaybackController controller;
  final AuthService auth;
  final VoidCallback? onOpenPlayer;

  @override
  State<SubscriptionsScreen> createState() => _SubscriptionsScreenState();
}

class _SubscriptionsScreenState extends State<SubscriptionsScreen> {
  List<Channel>? _channels;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.auth.addListener(_onAuthChanged);
    if (widget.auth.isSignedIn) _loadChannels();
  }

  @override
  void didUpdateWidget(covariant SubscriptionsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.auth != widget.auth) {
      oldWidget.auth.removeListener(_onAuthChanged);
      widget.auth.addListener(_onAuthChanged);
      if (widget.auth.isSignedIn) _loadChannels();
    }
  }

  @override
  void dispose() {
    widget.auth.removeListener(_onAuthChanged);
    super.dispose();
  }

  void _onAuthChanged() {
    if (!mounted) return;
    if (widget.auth.isSignedIn) {
      _loadChannels();
    } else {
      setState(() {
        _channels = null;
        _error = null;
        _loading = false;
      });
    }
  }

  Future<void> _loadChannels() async {
    final token = widget.auth.accessToken;
    if (token == null || token.isEmpty) {
      setState(() {
        _channels = null;
        _error = null;
        _loading = false;
      });
      return;
    }
    setState(() {
      _loading = _channels == null;
      _error = null;
    });
    try {
      final channels = await YouTubeFeed.subscriptions(
        token: token,
        maxResults: 30,
      );
      if (!mounted) return;
      setState(() {
        _channels = channels;
        _loading = false;
      });
    } on Exception catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<Page<VideoResult>> _loadFeed({String? pageToken}) async {
    final token = widget.auth.accessToken;
    if (token == null || token.isEmpty) return const Page(items: []);
    try {
      final items = await YouTubeFeed.latestFromSubscriptions(token: token);
      if (pageToken != null) return const Page(items: []);
      return Page(items: items);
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
          const TabHeader(
            title: 'Subscriptions',
            leading: Icons.subscriptions_rounded,
          ),
          Expanded(
            child: widget.auth.isSignedIn
                ? _buildSignedIn(context)
                : SignInPrompt(
                    auth: widget.auth,
                    title: 'See your subscriptions',
                    message:
                        'Sign in with Google to browse the channels you '
                        'subscribe to and their latest uploads.',
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSignedIn(BuildContext context) {
    return Column(
      children: [
        _buildChannels(),
        Expanded(
          child: FeedList(
            loadPage: _loadFeed,
            controller: widget.controller,
            onOpenPlayer: widget.onOpenPlayer,
            emptyIcon: Icons.subscriptions_outlined,
            emptyTitle: 'No recent uploads',
            emptySubtitle:
                'New uploads from your subscriptions will show up here.',
            subtitleOf: (v) => 'New upload',
          ),
        ),
      ],
    );
  }

  Widget _buildChannels() {
    if (_loading && _channels == null) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      );
    }
    if (_error != null && _channels == null) {
      return Padding(
        padding: const EdgeInsets.all(8),
        child: ErrorView(message: _error!, onRetry: _loadChannels),
      );
    }
    final channels = _channels ?? const <Channel>[];
    if (channels.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'No subscriptions yet — subscribe on YouTube to fill this.',
            style: const TextStyle(color: Colors.white54, fontSize: 13),
          ),
        ),
      );
    }
    return SizedBox(
      height: 96,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: channels.length,
        itemBuilder: (context, index) {
          final c = channels[index];
          return InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => _ChannelScreen(
                    channel: c,
                    controller: widget.controller,
                    auth: widget.auth,
                  ),
                ),
              );
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: SizedBox(
                width: 76,
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: const Color(0xFF2A2A2A),
                      backgroundImage: c.thumbnailUrl.isEmpty
                          ? null
                          : NetworkImage(c.thumbnailUrl),
                      child: c.thumbnailUrl.isEmpty
                          ? const Icon(
                              Icons.person_rounded,
                              color: Colors.white38,
                            )
                          : null,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      c.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ChannelScreen extends StatelessWidget {
  const _ChannelScreen({
    required this.channel,
    required this.controller,
    required this.auth,
  });

  final Channel channel;
  final PlaybackController controller;
  final AuthService auth;

  Future<List<VideoResult>> _load() {
    return YouTubeFeed.channelUploads(
      channelId: channel.id,
      token: auth.accessToken!,
    );
  }

  @override
  Widget build(BuildContext context) {
    return VideoListScreen(
      title: channel.title,
      load: _load,
      controller: controller,
      shuffle: true,
      radio: false,
      shuffleLabel: 'Shuffle videos',
      emptyTitle: 'No uploads yet',
      emptySubtitle: 'This channel hasn\'t uploaded anything recently.',
    );
  }
}
