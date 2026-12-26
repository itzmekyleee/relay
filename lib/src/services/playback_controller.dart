import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../models/video_result.dart';
import 'history_service.dart';
import 'player_queue.dart';
import 'youtube_api.dart';

/// Owns the YouTube IFrame player controller and the session watch history,
/// surviving across tabs so playback continues while browsing. Also records
/// local play history, implements shuffle / continuous "radio" playback for
/// playlists, and fetches related videos for the player screen.
///
/// Videos are played by the official YouTube IFrame Player API (embedded in a
/// WebView), so playback keeps working without fragile stream extraction.
class PlaybackController extends ChangeNotifier {
  /// Client identity sent to YouTube as both the page origin (and therefore
  /// the HTTP Referer for subresources) and the `origin` / `widget_referrer`
  /// player vars. Without this YouTube rejects embedded playback with error
  /// 153 (missing API client identity). Matches the app's Android package id.
  static const String youtubeClientOrigin = 'https://com.turno.relay';

  PlaybackController({required this.history}) {
    youtube = YoutubePlayerController(
      params: const YoutubePlayerParams(
        showControls: false,
        showFullscreenButton: false,
        enableKeyboard: false,
        privacyEnhancedMode: false,
        origin: youtubeClientOrigin,
        videoStateUpdateInterval: 200,
      ),
      onWebResourceError: (resourceError) {
        // Only surface main-frame failures; sub-resource failures are noisy.
        if (resourceError.isForMainFrame == true) {
          error = 'Could not load the YouTube player.\nCheck your connection '
              'and try again.';
          _loading = false;
          notifyListeners();
        }
      },
    );
    _valueSub = youtube.stream.listen(_onValueChanged);
    _stateSub = youtube.videoStateStream.listen(_onVideoState);
  }

  late final YoutubePlayerController youtube;
  late final StreamSubscription<YoutubePlayerValue> _valueSub;
  late final StreamSubscription<YoutubeVideoState> _stateSub;

  final PlayerQueue _queue = PlayerQueue();
  final HistoryService history;
  final Random _random = Random();

  final StreamController<Duration> _positionController =
      StreamController<Duration>.broadcast();

  String? error;
  bool ended = false;
  bool shuffle = false;
  bool _loading = false;

  YoutubePlayerValue _value = YoutubePlayerValue();
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  double _volume = 100;
  int _loadToken = 0;
  bool _playerInitialized = false;

  /// Loads the embedded player HTML exactly once into the WebView, using
  /// [youtubeClientOrigin] as the document base URL so YouTube receives the
  /// client identity. Without this YouTube rejects embedded playback with error
  /// 153 (missing API client identity). Matches the app's Android package id.
  Future<void> ensurePlayerInitialized() async {
    if (_playerInitialized) return;
    _playerInitialized = true;
    try {
      await youtube.initWithParams(
        params: youtube.params,
        baseUrl: '$youtubeClientOrigin/',
      );
    } catch (error) {
      _playerInitialized = false;
      this.error = 'Could not load the YouTube player.\n'
          'Check your connection and try again.';
      _loading = false;
      notifyListeners();
    }
  }


  /// Related videos for the currently playing item (player screen list).
  List<VideoResult> related = const [];
  bool relatedLoading = false;
  String? _relatedForId;

  VideoResult? get current => _queue.current;

  /// True when there is a forward entry in the session watch history.
  bool get hasNext => _queue.hasNext;

  /// True when there is a previous entry in the session watch history.
  bool get hasPrevious => _queue.hasPrevious;

  /// Whether the player is currently playing (or buffering to keep playing).
  bool get isPlaying =>
      _value.playerState == PlayerState.playing ||
      _value.playerState == PlayerState.buffering;

  /// True while the player is stalled waiting for data.
  bool get isBuffering => _value.playerState == PlayerState.buffering;

  /// True while a video is being loaded / initialized.
  bool get isLoading => _loading;

  /// Current playback position of the active video.
  Duration get position => _position;

  /// Total duration of the active video (zero until metadata loads).
  Duration get duration => _duration;

  /// Player volume on a 0–100 scale.
  double get volume => _volume;

  /// Stream of playback position updates (used by the seek bar).
  Stream<Duration> get positionStream => _positionController.stream;

  /// Human-readable label for the quality YouTube is currently playing.
  String get qualityLabel {
    final q = _value.playbackQuality;
    if (q == null || q.isEmpty) return 'AUTO';
    final match = RegExp(r'(\d{3,4})p').firstMatch(q);
    if (match != null) return '${match.group(1)}p';
    return switch (q) {
      'small' => '240p',
      'medium' => '360p',
      'large' => '480p',
      'hd720' => '720p',
      'hd1080' => '1080p',
      'hd1440' => '1440p',
      'hd2160' => '2160p',
      _ => q.toUpperCase(),
    };
  }

  @override
  void dispose() {
    _valueSub.cancel();
    _stateSub.cancel();
    _positionController.close();
    unawaited(youtube.close());
    _queue.dispose();
    super.dispose();
  }

  void _onValueChanged(YoutubePlayerValue value) {
    final previous = _value;
    _value = value;

    if (value.error != YoutubeError.none) {
      final message = _messageForError(value.error);
      if (error != message || _loading) {
        error = message;
        _loading = false;
        notifyListeners();
      }
      return;
    }

    if (value.error == YoutubeError.none &&
        previous.error != YoutubeError.none &&
        error != null) {
      error = null;
      notifyListeners();
    }

    if (value.metaData.duration > Duration.zero &&
        value.metaData.duration != _duration) {
      _duration = value.metaData.duration;
    }

    if (value.playerState != previous.playerState) {
      if (value.playerState == PlayerState.playing) {
        error = null;
        _loading = false;
        ended = false;
      } else if (value.playerState == PlayerState.ended) {
        _handleEnded();
      }
      notifyListeners();
    }
  }

  void _onVideoState(YoutubeVideoState state) {
    if (state.position != _position) {
      _position = state.position;
      _positionController.add(_position);
    }
  }

  static String _messageForError(YoutubeError error) {
    return switch (error) {
      YoutubeError.notEmbeddable ||
      YoutubeError.sameAsNotEmbeddable ||
      YoutubeError.sameAsNotEmbeddable2 =>
        "This video can't be played here — its owner disabled embedding.\n"
            'Try a different one.',
      YoutubeError.videoNotFound || YoutubeError.cannotFindVideo =>
        "This video isn't available anymore.\nTry a different one.",
      YoutubeError.invalidParam =>
        "This video couldn't be loaded.\nTry a different one.",
      YoutubeError.html5Error ||
      YoutubeError.unknown ||
      YoutubeError.none =>
        'There was a problem playing this video.\nTry a different one.',
    };
  }

  void _handleEnded() {
    playNext();
  }

  /// Loads and plays a single video, recording it in local history.
  Future<void> loadAndPlay(VideoResult video) async {
    final token = ++_loadToken;
    error = null;
    ended = false;
    _loading = true;
    _position = Duration.zero;
    _duration = Duration.zero;
    _positionController.add(_position);
    notifyListeners();
    unawaited(history.record(video));
    // Clear any leftover error in the underlying controller so an identical
    // error code on the next video still surfaces as a fresh error event.
    youtube.update(error: YoutubeError.none);
    await ensurePlayerInitialized();

    try {
      await youtube.loadVideoById(videoId: video.videoId);
      if (token != _loadToken) return;
    } catch (_) {
      if (token != _loadToken) return;
      _loading = false;
      error = 'There was a problem playing this video.\nTry a different one.';
      notifyListeners();
      return;
    }

    // Resolve the real duration once the player is ready (best-effort).
    unawaited(_refreshDuration(token));
    unawaited(_refreshRelated(video));
  }

  Future<void> _refreshDuration(int token) async {
    try {
      final seconds = await youtube.duration;
      if (token != _loadToken) return;
      final d = Duration(milliseconds: (seconds * 1000).round());
      if (d > Duration.zero && d != _duration) {
        _duration = d;
        notifyListeners();
      }
    } catch (_) {
      // Duration is filled in from metadata when playback starts.
    }
  }

  /// Re-attempts playback of the current item (used by the error UI retry).
  Future<void> retry() async {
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

  /// When true and the playlist is exhausted, playback continues with random
  /// picks from [_radioPool] (used by the Music "Shuffle" mode).
  bool _radio = false;
  List<VideoResult> _radioPool = const [];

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

  Future<void> play() => youtube.playVideo();
  Future<void> pause() => youtube.pauseVideo();

  Future<void> togglePlay() async {
    if (isPlaying) {
      await pause();
    } else {
      await play();
    }
  }

  Future<void> seekTo(Duration target) async {
    var t = target;
    if (t < Duration.zero) t = Duration.zero;
    if (_duration > Duration.zero && t > _duration) t = _duration;
    _position = t;
    _positionController.add(_position);
    await youtube.seekTo(
      seconds: t.inMilliseconds / 1000,
      allowSeekAhead: true,
    );
  }

  Future<void> setVolume(double volume) async {
    _volume = volume.clamp(0, 100).toDouble();
    await youtube.setVolume(_volume.round());
  }

  /// Seeks relative to the current position, clamped to the stream bounds.
  Future<void> seekBy(Duration delta) async {
    var target = _position + delta;
    if (target < Duration.zero) target = Duration.zero;
    if (_duration > Duration.zero && target > _duration) target = _duration;
    await seekTo(target);
  }
}
