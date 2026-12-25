import 'package:flutter/material.dart' hide Page;

import '../models/video_result.dart';
import '../services/playback_controller.dart';
import '../services/youtube_api.dart';
import 'status_views.dart';
import 'video_tile.dart';

/// A self-managing, pull-to-refreshable list of video results with built-in
/// loading, error and empty states. Supports infinite scrolling when a page-
/// based loader ([loadPage]) is provided.
class FeedList extends StatefulWidget {
  const FeedList({
    super.key,
    this.load,
    this.loadPage,
    required this.controller,
    this.onShuffleAll,
    this.shuffleLabel = 'Shuffle all',
    this.emptyIcon = Icons.play_circle_outline_rounded,
    this.emptyTitle = 'Nothing here yet',
    this.emptySubtitle,
    this.subtitleOf,
    this.onVideoTap,
    this.onOpenPlayer,
  });

  /// One-shot loader (no pagination). Use [loadPage] instead when possible.
  final Future<List<VideoResult>> Function()? load;

  /// Page-based loader. When set, the list auto-loads further pages as the
  /// user scrolls near the bottom.
  final Future<Page<VideoResult>> Function({String? pageToken})? loadPage;

  final PlaybackController controller;

  /// When provided, a full-width "Shuffle" button is shown above the list.
  final VoidCallback? onShuffleAll;

  final String shuffleLabel;

  final IconData emptyIcon;
  final String emptyTitle;
  final String? emptySubtitle;
  final String? Function(VideoResult)? subtitleOf;
  final void Function(VideoResult video)? onVideoTap;

  /// Called before playing a tapped video so the shell can slide up the
  /// player panel.
  final VoidCallback? onOpenPlayer;

  @override
  State<FeedList> createState() => _FeedListState();
}

class _FeedListState extends State<FeedList> {
  final _scroll = ScrollController();
  final _seen = <String>{};
  List<VideoResult>? _data;
  String? _nextToken;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final pos = _scroll.position;
    if (pos.pixels >= pos.maxScrollExtent - 400) _loadMore();
  }

  Future<Page<VideoResult>> _fetch({String? pageToken}) async {
    if (widget.loadPage != null) {
      return widget.loadPage!(pageToken: pageToken);
    }
    final items = await widget.load?.call() ?? const <VideoResult>[];
    return Page(items: items);
  }

  Future<void> _load() async {
    setState(() {
      _loading = _data == null;
      _error = null;
    });
    try {
      final page = await _fetch();
      if (!mounted) return;
      setState(() {
        _data = [];
        _seen.clear();
        for (final v in page.items) {
          if (_seen.add(v.videoId)) _data!.add(v);
        }
        _nextToken = page.nextPageToken;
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

  Future<void> _loadMore() async {
    if (_loadingMore || _nextToken == null || _data == null) return;
    setState(() => _loadingMore = true);
    try {
      final page = await _fetch(pageToken: _nextToken);
      if (!mounted) return;
      setState(() {
        for (final v in page.items) {
          if (_seen.add(v.videoId)) _data!.add(v);
        }
        _nextToken = page.nextPageToken;
        _loadingMore = false;
      });
    } on Exception {
      if (!mounted) return;
      setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _data == null) return const LoadingView();
    if (_error != null && _data == null) {
      return ErrorView(message: _error!, onRetry: _load);
    }

    final data = _data ?? const <VideoResult>[];
    return Column(
      children: [
        if (widget.onShuffleAll != null && data.isNotEmpty) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: FilledButton.icon(
                onPressed: widget.onShuffleAll,
                icon: const Icon(Icons.shuffle_rounded, size: 18),
                label: Text(widget.shuffleLabel),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  textStyle: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
        Expanded(
          child: data.isEmpty
              ? EmptyView(
                  icon: widget.emptyIcon,
                  title: widget.emptyTitle,
                  subtitle: widget.emptySubtitle,
                )
              : AnimatedBuilder(
                  animation: widget.controller,
                  builder: (context, _) => RefreshIndicator(
                    onRefresh: _load,
                    child: ListView.builder(
                      controller: _scroll,
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.only(bottom: 16),
                      itemCount: data.length + (_nextToken == null ? 0 : 1),
                      itemBuilder: (context, index) {
                        if (index >= data.length) {
                          return const Padding(
                            padding: EdgeInsets.all(20),
                            child: Center(
                              child: SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(strokeWidth: 2.5),
                              ),
                            ),
                          );
                        }
                        final v = data[index];
                        return VideoTile(
                          video: v,
                          isCurrent:
                              v.videoId == widget.controller.current?.videoId,
                          subtitle: widget.subtitleOf?.call(v),
                          onTap: () {
                            widget.onOpenPlayer?.call();
                            (widget.onVideoTap ?? widget.controller.playFromSearch)(v);
                          },
                        );
                      },
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}
