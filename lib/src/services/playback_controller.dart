import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/video_result.dart';
import 'history_service.dart';
import 'player_queue.dart';
import 'stream_resolver.dart';
import 'youtube_api.dart';

/// Cached stream options with a timestamp for TTL-based expiry.
class CacheEntry {
  const CacheEntry({
    required this.options,
    required this.timestamp,
  });
  final List<StreamOption> options;
  final DateTime timestamp;
}

/// Owns the native media player ([Player]) and the session watch history,
/// surviving across tabs so playback continues while browsing. Also records
/// local play history, implements shuffle / continuous "radio" playback for
/// playlists, fetches related videos for the player screen, and supports
/// quality selection.
///
/// Videos are played directly as streams resolved by [StreamResolver], so
/// there is no YouTube embed / web chrome — the player looks fully native.
class PlaybackController extends ChangeNotifier {
  PlaybackController({required this.history}) {
    engine = Player();
    _sub = engine.stream.playlist.listen((_) {
      error = null;
      ended = false;
      notifyListeners();
    });
    _completedSub = engine.stream.completed.listen((done) {
      if (done) _handleEnded();
    });
    _playingSub = engine.stream.playing.listen((_) => notifyListeners());
    _errorSub = engine.stream.error.listen((message) {
      error = _sanitizeError(message);
      notifyListeners();
    });
    unawaited(_loadPrefs());
  }

  static const String _prefQualityKey = 'relay.preferred_quality_height';

  static const Map<String, String> _streamHeaders = {
    'User-Agent':
        'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 '
            '(KHTML, like Gecko) Chrome/137.0.0.0 Mobile Safari/537.36',
    'Referer': 'https://www.youtube.com/',
    'Origin': 'https://www.youtube.com',
  };

  late final Player engine;
  late final StreamSubscription _sub;
  late final StreamSubscription _completedSub;
  late final StreamSubscription _playingSub;
  late final StreamSubscription _errorSub;

  final PlayerQueue _queue = PlayerQueue();
  final HistoryService history;
  final Random _random = Random();
  final StreamResolver _resolver = const StreamResolver();
  final Map<String, CacheEntry> _streamCache = {};

  CacheEntry? _fetchCached(String videoId) {
    final entry = _streamCache[videoId];
    if (entry != null && DateTime.now().difference(entry.timestamp) < _cacheTtl) {
      return entry;
    }
    return null;
  }

  void _expireCacheEntry(String videoId) {
    _streamCache.remove(videoId);
  }

  static const Duration _cacheTtl = Duration(hours: 3);

  String? error;
  bool ended = false;
  bool shuffle = false;
  bool _loading = false;

  /// The stream option currently playing (null until a stream resolves).
  StreamOption? currentQuality;

  /// Preferred maximum quality height (0 = best available). Persisted.
  int preferredQualityHeight = 0;

  SharedPreferences? _prefs;

  /// Related videos for the currently playing item (player screen list).
  List<VideoResult> related = const [];
  bool relatedLoading = false;
  String? _relatedForId;

  /// Incremented on each load so a slow resolution can't clobber a newer one.
  int _loadToken = 0;

  /// When true and the playlist is exhausted, playback continues with random
  /// picks from [_radioPool] (used by the Music "Shuffle" mode).
  bool _radio = false;
  List<VideoResult> _radioPool = const [];

  VideoResult? get current => _queue.current;

  /// True when there is a forward entry in the session watch history.
  bool get hasNext => _queue.hasNext;

  /// True when there is a previous entry in the session watch history.
  bool get hasPrevious => _queue.hasPrevious;

  /// Whether the native player is currently producing audio.
  bool get isPlaying => engine.state.playing;

  /// True while a stream is being resolved / opened.
  bool get isLoading => _loading;

  /// Resolved quality options for the current video (empty until resolved).
  List<StreamOption> get availableQualities =>
      current == null
          ? const []
          : (_fetchCached(current!.videoId)?.options ?? const []);

  Future<void> _loadPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _prefs = prefs;
      preferredQualityHeight = prefs.getInt(_prefQualityKey) ?? 0;
      notifyListeners();
    } catch (_) {
      // Preferences are optional; defaults work fine without them.
    }
  }

  @override
  void dispose() {
    _sub.cancel();
    _completedSub.cancel();
    _playingSub.cancel();
    _errorSub.cancel();
    engine.dispose();
    _queue.dispose();
    super.dispose();
  }

  void _handleEnded() {
    playNext();
  }

  /// Loads and plays a single video, recording it in local history.
  ///
  /// Stream sources are tried most-reliable-first; if one fails to open
  /// (e.g. YouTube rejects it), the next candidate plays automatically.
  Future<void> loadAndPlay(VideoResult video) async {
    error = null;
    ended = false;
    _loading = true;
    final token = ++_loadToken;
    notifyListeners();
    unawaited(history.record(video));

    try {
      var options = await _optionsFor(video.videoId);
      if (token != _loadToken) return; // A newer video was requested meanwhile.
      if (options.isEmpty) {
        throw const StreamResolveException(
          'Could not resolve a playable stream for this video.',
        );
      }

      var played = false;
      for (final option in _candidateOrder(options)) {
        played = await _openOption(option, token);
        if (token != _loadToken) return;
        if (played) break;
        // Drop the failed source so it is never retried for this video.
        _dropOption(video.videoId, option);
        final cached = _streamCache[video.videoId];
        options = cached?.options ?? options;
      }
      if (!played) {
        error = "Couldn't play this video.\nTry a different one.";
      }
    } catch (e) {
      if (token != _loadToken) return;
      error = e is StreamResolveException
          ? e.message
          : 'There was a problem playing this video.\nTry a different one.';
    } finally {
      if (token == _loadToken) {
        _loading = false;
        notifyListeners();
      }
    }
    unawaited(_refreshRelated(video));
  }

  Future<List<StreamOption>> _optionsFor(String videoId) async {
    final cached = _fetchCached(videoId);
    if (cached != null) return cached.options;
    final options = await _resolver.resolveAll(videoId);
    _streamCache[videoId] = CacheEntry(options: options, timestamp: DateTime.now());
    return options;
  }

void _dropOption(String videoId, StreamOption option) {
    final entry = _streamCache[videoId];
    if (entry == null) return;
    final remaining = entry.options.where((o) => o.url != option.url).toList();
    _streamCache[videoId] = CacheEntry(options: remaining, timestamp: DateTime.now());
  }

  /// Orders candidates for playback attempts: the user's preferred pick
  /// first, then everything else most-reliable-first.
  List<StreamOption> _candidateOrder(List<StreamOption> options) {
    final picked = _pickOption(options);
    final rest = options.where((o) => o.url != picked.url).toList()
      ..sort(_compareReliability);
    return [picked, ...rest];
  }

  /// Reliability order: combined MP4 → HLS → video-only + external audio,
  /// highest resolution first within each group.
  static int _compareReliability(StreamOption a, StreamOption b) {
    int rank(StreamOption o) {
      if (o.isHls) return 1;
      if (o.hasSeparateAudio) return 2;
      return 0;
    }
    final r = rank(a).compareTo(rank(b));
    if (r != 0) return r;
    return b.height.compareTo(a.height);
  }

  /// Picks the option matching the saved preference.
  ///
  /// An explicit preference picks the highest resolution at or below it
  /// (falling back to the lowest available). Auto means *most reliable*:
  /// best combined MP4, then HLS, then anything — NOT blindly the highest,
  /// since high-resolution adaptive URLs are frequently rejected by YouTube.
  StreamOption _pickOption(List<StreamOption> options) {
    if (preferredQualityHeight > 0) {
      for (final o in options) {
        if (o.height <= preferredQualityHeight) return o;
      }
      return options.last;
    }
    final combined = options
        .where((o) => !o.hasSeparateAudio && !o.isHls)
        .toList();
    if (combined.isNotEmpty) return combined.first;
    final hls = options.where((o) => o.isHls).toList();
    if (hls.isNotEmpty) return hls.first;
    return options.first;
  }

  /// Opens [option] and verifies playback actually starts. Returns false so
  /// the caller can fall back to another source when YouTube rejects the URL
  /// or the external audio track never attaches.
  Future<bool> _openOption(StreamOption option, int token) async {
    error = null;
    final finishWatch = _beginPlaybackWatch();
    await _applyExternalAudio(option.audioUrl);
    await engine.open(
      Media(option.url, httpHeaders: _streamHeaders),
      play: true,
    );
    if (token != _loadToken) return true;

    final started = await finishWatch();
    if (token != _loadToken) return true;
    if (!started) return false;

    error = null;

    // Adaptive streams must show a real audio track; otherwise the external
    // audio failed to open and the video would play muted.
    if (option.hasSeparateAudio) {
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      if (token != _loadToken) return true;
      if (!_hasAudioTrack()) {
        currentQuality = null;
        notifyListeners();
        return false;
      }
    }

    currentQuality = option;
    notifyListeners();
    return true;
  }

  /// Starts watching the engine for one playback attempt. Must be called
  /// BEFORE [engine.open] so early failures are never missed; await the
  /// returned closure for the outcome.
  ///
  /// Outcome: position > 0 → success; engine error → failure; quiet timeout →
  /// failure (a stall shouldn't burn every candidate).
  Future<bool> Function() _beginPlaybackWatch({
    Duration timeout = const Duration(seconds: 10),
  }) {
    final completer = Completer<bool>();
    late final StreamSubscription<Duration> posSub;
    late final StreamSubscription<String> errSub;

    void finish(bool ok) {
      if (!completer.isCompleted) completer.complete(ok);
      posSub.cancel();
      errSub.cancel();
    }

    posSub = engine.stream.position.listen((p) {
      if (p > Duration.zero) finish(true);
    });
    errSub = engine.stream.error.listen((_) => finish(false));
    final timer = Timer(timeout, () => finish(false));

    return () async {
      final ok = await completer.future;
      timer.cancel();
      return ok;
    };
  }

  bool _hasAudioTrack() {
    try {
      final rate = (engine.state.audioParams.sampleRate as num?) ?? 0;
      if (rate > 0) return true;
    } catch (_) {}
    try {
      if (engine.state.tracks.audio.isNotEmpty) return true;
    } catch (_) {}
    return false;
  }

  /// Points mpv at an external audio track for adaptive (video-only) streams.
  /// Passing null clears any previously attached track.
  Future<void> _applyExternalAudio(String? audioUrl) async {
    final platform = engine.platform;
    if (platform == null) return;
    try {
      (platform as dynamic).setProperty('audio-files', audioUrl ?? '');
    } catch (_) {
      // External audio unsupported here; progressive streams still play fine.
    }
  }

  /// Strips raw URLs from player errors so users never see a wall of text.
  static String _sanitizeError(String message) {
    final cleaned = message
        .replaceAll(RegExp(r'https?://\S+'), 'stream')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isEmpty) return 'Could not open this stream.';
    return cleaned;
  }

  /// Persists [option]'s height as the quality preference and applies it to
  /// the current video when it differs from what is playing.
  Future<void> chooseQuality(StreamOption option) async {
    preferredQualityHeight = option.height;
    unawaited(_prefs?.setInt(_prefQualityKey, option.height));
    final playing = currentQuality;
    if (playing == null ||
        (playing.height == option.height &&
            playing.hasSeparateAudio == option.hasSeparateAudio)) {
      notifyListeners();
      return;
    }
    await switchQuality(option);
  }

  /// Resets the preference to best-available and applies it immediately.
  Future<void> useBestQuality() async {
    preferredQualityHeight = 0;
    unawaited(_prefs?.setInt(_prefQualityKey, 0));
    final options = availableQualities;
    if (options.isEmpty) {
      notifyListeners();
      return;
    }
    final target = _pickOption(options);
    final playing = currentQuality;
    if (playing != null &&
        playing.url == target.url &&
        playing.height == target.height) {
      notifyListeners();
      return;
    }
    await switchQuality(target);
  }

  /// Switches the playing stream to [option], preserving position & state.
  /// If the new source fails to open, other sources are tried automatically
  /// before restoring the previous one.
  Future<void> switchQuality(StreamOption option) async {
    final previous = currentQuality;
    final position = engine.state.position;
    final wasPlaying = engine.state.playing;
    final token = ++_loadToken;
    _loading = true;
    notifyListeners();

    var ok = await _reopen(option, position, wasPlaying, token);
    if (token != _loadToken) return;
    if (!ok) {
      _dropCurrentVideoOption(option);
      final alternatives =
          availableQualities.where((o) => o.url != option.url).toList()
            ..sort(_compareReliability);
      for (final alt in alternatives) {
        ok = await _reopen(alt, position, wasPlaying, token);
        if (token != _loadToken) return;
        if (ok) break;
        _dropCurrentVideoOption(alt);
      }
    }
    if (!ok && previous != null) {
      // Last resort: restore whatever was playing before the switch.
      ok = await _reopen(previous, position, wasPlaying, token);
      if (token != _loadToken) return;
      if (!ok) error = 'Could not switch quality.\nPlease try again.';
    }

    if (token == _loadToken) {
      _loading = false;
      notifyListeners();
    }
  }

  void _dropCurrentVideoOption(StreamOption option) {
    final id = current?.videoId;
    if (id != null) _dropOption(id, option);
  }

  /// Opens [option] at [position], resuming [resume] playback.
Future<bool> _reopen(
    StreamOption option,
    Duration position,
    bool resume,
    int token,
    ) async {
    final finishWatch = _beginPlaybackWatch();
    await _applyExternalAudio(option.audioUrl);
    await engine.open(
      Media(option.url, httpHeaders: _streamHeaders),
      play: resume,
    );
    if (token != _loadToken) return true;
    if (position > Duration.zero) {
      try {
        await engine.seek(position);
      } catch (_) {}
    }
    final started = await finishWatch();
    if (token != _loadToken) return true;
    if (!started) return false;

    error = null;

    if (option.hasSeparateAudio) {
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      if (token != _loadToken) return true;
      if (!_hasAudioTrack()) return false;
    }

    currentQuality = option;
    notifyListeners();
    return true;
  }

  /// Re-attempts playback of the current item (used by the error UI retry).
  Future<void> retry() async {
    _expireCacheEntry(_queue.current!.videoId);
    final current = _queue.current;
    if (current != null) await loadAndPlay(current);
  }

  /// Fetches related videos for [video], excluding everything already watched
  /// this session. Best-effort: failures leave the list empty.
  Future<void> _refreshRelated(VideoResult video) async {
    if (video.videoId == _relatedForId && related.isNotEmpty) return;
    _relatedForId = video.videoId;
    relatedLoading = true;
    related = const [];
    notifyListeners();

    List<VideoResult> results = const [];
    try {
      results = await YouTubeApi.search(video.title, maxResults: 15);
    } catch (_) {
      // Related suggestions are best-effort; never break playback for them.
    }

    if (_relatedForId != video.videoId) return;
    final watched = _queue.items.map((e) => e.videoId).toSet();
    final out = <VideoResult>[];
    for (final v in results) {
      if (v.videoId == video.videoId) continue;
      if (watched.contains(v.videoId)) continue;
      if (out.any((e) => e.videoId == v.videoId)) continue;
      out.add(v);
      if (out.length >= 12) break;
    }
    related = out;
    relatedLoading = false;
    notifyListeners();
  }

  /// Plays a tapped related video right away.
  Future<void> playRelated(VideoResult video) => playFromSearch(video);

  /// Plays a search result immediately and enters the session history.
  Future<void> playFromSearch(VideoResult video) async {
    _radio = false;
    _radioPool = const [];
    _queue.playNow(video);
    await loadAndPlay(video);
  }

  /// Plays a whole list as a playlist. With [shuffle] the order is randomized;
  /// with [radio] the list keeps playing indefinitely with random picks once
  /// exhausted.
  Future<void> playList(
    List<VideoResult> videos, {
    bool shuffle = false,
    bool radio = false,
    int startIndex = 0,
  }) async {
    _queue.clear();
    if (videos.isEmpty) return;

    final items = List.of(videos);
    if (shuffle) items.shuffle(_random);

    final start = startIndex >= 0 && startIndex < items.length
        ? startIndex
        : 0;
    for (final v in items) {
      _queue.addToUpNext(v);
    }
    _queue.jumpTo(start);

    this.shuffle = shuffle;
    _radio = radio;
    _radioPool = radio ? List.of(videos) : const [];
    _relatedForId = null;
    notifyListeners();

    await loadAndPlay(items[start]);
  }

  Future<void> playNext() async {
    if (shuffle && _queue.length > 1) {
      var idx = _random.nextInt(_queue.length);
      if (idx == _queue.currentIndex) idx = (idx + 1) % _queue.length;
      final v = _queue.jumpTo(idx);
      if (v != null) return loadAndPlay(v);
    }

    final next = _queue.next();
    if (next != null) return loadAndPlay(next);

    if (_radio && _radioPool.isNotEmpty) {
      return loadAndPlay(_radioPool[_random.nextInt(_radioPool.length)]);
    }

    // No forward history left: continue automatically with the next related
    // video that hasn't been watched yet.
    final rel = related.where((v) => !_queue.contains(v.videoId)).toList();
    if (rel.isNotEmpty) return playFromSearch(rel.first);

    ended = true;
    notifyListeners();
  }

  Future<void> playPrevious() async {
    final v = _queue.previous();
    if (v != null) return loadAndPlay(v);
  }

  void setShuffle(bool value) {
    shuffle = value;
    notifyListeners();
  }

  Future<void> play() => engine.play();
  Future<void> pause() => engine.pause();
  Future<void> togglePlay() => engine.playOrPause();
  Future<void> seekTo(Duration position) => engine.seek(position);
  Future<void> setVolume(double volume) => engine.setVolume(volume);

  /// Seeks relative to the current position, clamped to the stream bounds.
  Future<void> seekBy(Duration delta) async {
    final duration = engine.state.duration;
    var target = engine.state.position + delta;
    if (target < Duration.zero) target = Duration.zero;
    if (duration > Duration.zero && target > duration) target = duration;
    await engine.seek(target);
  }
}
