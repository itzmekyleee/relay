import 'dart:async';

import 'package:flutter/material.dart' hide Page;

import '../../config.dart';
import '../models/video_result.dart';
import '../services/playback_controller.dart';
import '../services/youtube_api.dart';
import '../theme.dart';

/// Opens the search bottom sheet. When [musicOnly] is true the Music filter is
/// pre-selected.
Future<void> showSearchSheet(
  BuildContext context,
  PlaybackController controller, {
  bool musicOnly = false,
  VoidCallback? onOpenPlayer,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => SearchSheet(
      initialMusic: musicOnly,
      onOpenPlayer: onOpenPlayer,
      onPlay: controller.playFromSearch,
    ),
  );
}

class SearchSheet extends StatefulWidget {
  const SearchSheet({
    super.key,
    required this.onPlay,
    this.onOpenPlayer,
    this.initialMusic = false,
  });

  final void Function(VideoResult video) onPlay;
  final VoidCallback? onOpenPlayer;
  final bool initialMusic;

  @override
  State<SearchSheet> createState() => _SearchSheetState();
}

class _SearchSheetState extends State<SearchSheet> {
  final _controller = TextEditingController();
  Timer? _debounce;
  final _scroll = ScrollController();
  final _seen = <String>{};
  List<VideoResult> _results = [];
  String? _nextToken;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  String _query = '';
  bool _music = false;
  String? _duration;
  String? _playingUri;

  @override
  void initState() {
    super.initState();
    _music = widget.initialMusic;
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final pos = _scroll.position;
    if (pos.pixels >= pos.maxScrollExtent - 400) _loadMore();
  }

  void _onChanged(String query) {
    _debounce?.cancel();
    final q = query.trim();
    setState(() {
      _query = q;
      _loading = true;
    });
    if (q.isEmpty) {
      setState(() {
        _results = [];
        _seen.clear();
        _nextToken = null;
        _loading = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 400), () => _search(reset: true));
  }

  void _setMusic(bool v) {
    if (_music == v) return;
    setState(() {
      _music = v;
      if (_query.isNotEmpty) {
        _search(reset: true);
      }
    });
  }

  void _setDuration(String? d) {
    if (_duration == d) return;
    setState(() {
      _duration = d;
      if (_query.isNotEmpty) {
        _search(reset: true);
      }
    });
  }

  Future<void> _search({required bool reset}) async {
    if (_query.isEmpty) return;
    if (!reset && (_loadingMore || _nextToken == null)) return;
    final token = reset ? null : _nextToken;
    if (reset) setState(() => _loading = true);
    if (!reset) setState(() => _loadingMore = true);

    try {
      final page = await YouTubeApi.searchPage(
        _query,
        videoCategoryId: _music ? Config.musicCategoryId : null,
        videoDuration: _duration,
        pageToken: token,
      );
      if (!mounted) return;
      setState(() {
        if (reset) {
          _results = [];
          _seen.clear();
        }
        for (final v in page.items) {
          if (_seen.add(v.videoId)) _results.add(v);
        }
        _nextToken = page.nextPageToken;
        _loading = false;
        _loadingMore = false;
        _error = null;
      });
    } on Exception catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        if (reset) _error = e.toString();
      });
    }
  }

  Future<void> _loadMore() => _search(reset: false);

  void _play(VideoResult v) {
    setState(() => _playingUri = v.videoId);
    Future.delayed(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      Navigator.of(context).pop();
      widget.onOpenPlayer?.call();
      widget.onPlay(v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final keyboardInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboardInset),
      child: DraggableScrollableSheet(
        initialChildSize: 0.92,
        minChildSize: 0.55,
        maxChildSize: 1.0,
        expand: false,
        builder: (context, scrollController) => Column(
          children: [
            const SizedBox(height: 10),
            _dragHandle(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 8),
              child: Row(
                children: [
                  const Text(
                    'Search',
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: 'Close',
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _controller,
                autofocus: true,
                onChanged: _onChanged,
                textInputAction: TextInputAction.search,
                onSubmitted: (q) {
                  if (q.trim().isNotEmpty) _search(reset: true);
                },
                decoration: const InputDecoration(
                  hintText: 'Songs, artists, albums, videos…',
                  prefixIcon: Icon(Icons.search, color: Colors.white54),
                ),
              ),
            ),
            _filters(),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _filters() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _filterChip(
              label: 'All',
              selected: !_music,
              onSelected: (_) => _setMusic(false),
            ),
            const SizedBox(width: 8),
            _filterChip(
              label: 'Music',
              selected: _music,
              onSelected: (_) => _setMusic(true),
            ),
            const SizedBox(width: 12),
            _durationChip('Any', null),
            _durationChip('Short', 'short'),
            _durationChip('Medium', 'medium'),
            _durationChip('Long', 'long'),
          ],
        ),
      ),
    );
  }

  Widget _durationChip(String label, String? value) {
    final selected = _duration == value;
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: _filterChip(label: label, selected: selected, onSelected: (_) => _setDuration(selected ? null : value)),
    );
  }

  Widget _filterChip({
    required String label,
    required bool selected,
    required ValueChanged<bool> onSelected,
  }) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: onSelected,
      showCheckmark: false,
    );
  }

  Widget _dragHandle() => Container(
    width: 40,
    height: 4,
    decoration: BoxDecoration(
      color: Colors.white24,
      borderRadius: BorderRadius.circular(2),
    ),
  );

  Widget _buildBody() {
    if (_loading && _results.isEmpty && _query.isNotEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _results.isEmpty) {
      return _message(
        icon: Icons.error_outline_rounded,
        title: 'Search failed',
        subtitle: _error!,
      );
    }
    if (_results.isEmpty) {
      return _message(
        icon: Icons.search_rounded,
        title: _query.isEmpty ? 'Type to search' : 'No results',
        subtitle: _query.isEmpty
            ? 'Search songs, artists, albums or videos.'
            : 'Nothing found for “$_query”. Try different filters.',
      );
    }

    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.only(bottom: 24),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: _results.length + (_nextToken == null ? 0 : 1),
      itemBuilder: (context, index) {
        if (index >= _results.length) {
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
        final v = _results[index];
        final isPlaying = _playingUri == v.videoId;
        return _ResultTile(
          video: v,
          isPlaying: isPlaying,
          onTap: isPlaying ? null : () => _play(v),
        );
      },
    );
  }

  Widget _message({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return ListView(
      children: [
        const SizedBox(height: 56),
        Icon(icon, size: 52, color: Colors.white24),
        const SizedBox(height: 14),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 36),
          child: Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white54, fontSize: 14),
          ),
        ),
      ],
    );
  }
}

class _ResultTile extends StatelessWidget {
  const _ResultTile({
    required this.video,
    required this.isPlaying,
    required this.onTap,
  });

  final VideoResult video;
  final bool isPlaying;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final v = video;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 88,
          height: 52,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.network(
                v.thumbnail,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const ColoredBox(
                  color: Color(0xFF2A2A2A),
                  child: Icon(Icons.music_video_rounded, color: Colors.white24),
                ),
              ),
              if (v.duration != null)
                Positioned(
                  right: 4,
                  bottom: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      durationShort(v.duration!),
                      style: const TextStyle(
                        fontSize: 10,
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      title: Text(
        v.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, height: 1.25),
      ),
      subtitle: Text(
        v.channelName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: Colors.white54, fontSize: 12.5),
      ),
      trailing: isPlaying
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(Icons.play_circle_outline_rounded, color: kAccent),
      onTap: onTap,
    );
  }

  static String durationShort(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }
}