import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../config.dart';

/// One selectable playback variant for a video.
///
/// Progressive options (up to 720p) carry combined audio+video in [url].
/// Higher resolutions use a video-only stream plus a separate audio track
/// in [audioUrl], which the player attaches as an external audio file.
class StreamOption {
  const StreamOption({
    required this.label,
    required this.height,
    required this.url,
    this.audioUrl,
    this.isHls = false,
  });

  /// Human-readable label, e.g. "720p" or "1080p60".
  final String label;

  /// Vertical resolution, e.g. 720.
  final int height;

  /// Video URL (combined audio+video when [audioUrl] is null).
  final String url;

  /// Separate audio track URL for adaptive (video-only) streams.
  final String? audioUrl;

  /// True for HLS manifests (adaptive, self-contained).
  final bool isHls;

  bool get hasSeparateAudio => audioUrl != null && audioUrl!.isNotEmpty;
}

/// Resolves direct, playable media URLs for a YouTube video WITHOUT the
/// official embed or app. Used so Relay can play videos in a fully native
/// player (no YouTube web chrome / branding).
class StreamResolver {
  const StreamResolver();

  /// Client configurations for InnerTube player API requests.
  /// Raced in parallel so the fastest reliable result wins.
  static const List<Map<String, String>> _clients = [
    {
      'clientName': 'WEB',
      'clientVersion': '2.20250425.00.00',
      'userAgent':
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
              '(KHTML, like Gecko) Chrome/137.0.0.0 Safari/537.36',
    },
    {
      'clientName': 'ANDROID',
      'clientVersion': '20.04.39',
      'userAgent':
          'com.google.android.youtube/20.04.39 (Linux; U; Android 14) gzip',
    },
    {
      'clientName': 'ANDROID_MUSIC',
      'clientVersion': '7.12.52',
      'userAgent':
          'com.google.android.apps.youtube.music/7.12.52 (Linux; U; Android 14) gzip',
    },
  ];

  /// Public Piped instances that proxy YouTube stream extraction server-side.
  /// Raced in parallel with 5s timeout each.
  static const List<String> _pipedInstances = [
    'pipedapi.kavin.rocks',
    'pipedapi.adminforge.de',
    'api.piped.yt',
    'pipedapi.ducks.party',
    'pipedapi.reallyaweso.me',
  ];

  /// Resolves every available quality for [videoId], sorted best-first.
  ///
  /// Sources that only expose video-only adaptive URLs (which YouTube
  /// frequently rejects without a PO token) are skipped in favour of any
  /// source offering combined streams or an HLS manifest. InnerTube clients
  /// are raced in parallel so the fastest reliable result wins.
  Future<List<StreamOption>> resolveAll(String videoId) async {
    List<StreamOption>? fallback;

    // Race all InnerTube clients in parallel
    final clientFutures = _clients.map((client) async {
      try {
        final options = await _qualitiesViaInnerTube(videoId, client);
        if (options.isNotEmpty) {
          if (_hasReliable(options)) return _finalize(options);
          fallback ??= options;
        }
      } catch (_) {
        // Try the next client configuration.
      }
    });

    // Explicitly type-stable: Future.wait may infer List<List<StreamOption>?>
    // but each future returns List<StreamOption> (never null) via const [].
    final clientResults = (await Future.wait(clientFutures)) as List<List<StreamOption>>;
    for (final options in clientResults) {
      if (options.isNotEmpty && _hasReliable(options)) {
        return _finalize(options);
      }
      if (options.isNotEmpty) {
        fallback ??= options;
      }
    }

    // Parallel Piped racing with short timeouts
    final pipedFutures = _pipedInstances.map((instance) async {
      try {
        final options = await _qualitiesViaPiped(videoId, instance);
        if (options.isNotEmpty) {
          if (_hasReliable(options)) return _finalize(options);
          fallback ??= options;
        }
      } catch (_) {
        // Try the next instance.
      }
    });

    final pipedResults = (await Future.wait(pipedFutures)) as List<List<StreamOption>>;
    for (final options in pipedResults) {
      if (options.isNotEmpty && _hasReliable(options)) {
        return _finalize(options);
      }
      if (options.isNotEmpty) {
        fallback ??= options;
      }
    }

    if (fallback != null) return _finalize(fallback as List<StreamOption>);

    throw StreamResolveException(
      'Could not resolve a playable stream for this video.',
    );
  }

  /// True when the list contains at least one self-contained option
  /// (combined MP4 or HLS manifest).
  static bool _hasReliable(List<StreamOption> options) =>
      options.any((o) => !o.hasSeparateAudio);

  /// Deduplicates by height (preferring combined streams) and sorts by
  /// resolution, highest first.
  static List<StreamOption> _finalize(List<StreamOption> options) {
    final byHeight = <int, StreamOption>{};
    for (final o in options) {
      final existing = byHeight[o.height];
      if (existing == null || (existing.hasSeparateAudio && !o.hasSeparateAudio)) {
        byHeight[o.height] = o;
      }
    }
    final list = byHeight.values.toList()
      ..sort((a, b) => b.height.compareTo(a.height));
    return list;
  }

  /// Resolves every available quality for [videoId] via InnerTube's
  /// /youtubei/v1/player endpoint using [client] configuration.
  Future<List<StreamOption>> _qualitiesViaInnerTube(
    String videoId,
    Map<String, String> client,
  ) async {
    final name = client['clientName']!;
    final version = client['clientVersion']!;

    final clientContext = <String, String>{
      'clientName': name,
      'clientVersion': version,
      'hl': 'en',
      'gl': 'US',
      if (name != 'WEB') ...{
        'androidSdkVersion': '30',
        'osName': 'Android',
        'osVersion': '13',
      },
    };

    final body = jsonEncode({
      'context': {'client': clientContext},
      'videoId': videoId,
      'contentCheckOk': true,
      'racyCheckOk': true,
      'playbackContext': {
        'contentPlaybackContext': {'html5Preference': 'HTML5_PREF_WANTS'},
      },
    });

    final resp = await http
        .post(
          Uri.parse(
            'https://www.youtube.com/youtubei/v1/player?key=${Config.innerTubeApiKey}',
          ),
          headers: {
            'Content-Type': 'application/json',
            'Accept': '*/*',
            'User-Agent': client['userAgent'] ?? 'Relay/1.0',
            'X-YouTube-Client-Name': name,
            'X-YouTube-Client-Version': version,
          },
          body: body,
        )
        .timeout(const Duration(seconds: 12));

    if (resp.statusCode != 200) return const [];

    final dynamic decoded;
    try {
      decoded = jsonDecode(resp.body);
    } catch (_) {
      return const [];
    }
    if (decoded is! Map<String, dynamic>) return const [];

    final streaming = decoded['streamingData'];
    if (streaming is! Map<String, dynamic>) return const [];

    final options = <StreamOption>[];

    // 1. HLS manifest (adaptive, combined audio+video) — most reliable,
    //    always kept as a candidate; prefer this over adaptive video-only.
    final hls = streaming['hlsManifestUrl'];
    if (hls is String && hls.isNotEmpty) {
      options.add(StreamOption(label: 'Auto', height: 2160, url: hls, isHls: true));
    }

    // 2. Progressive (combined audio+video) MP4s — most reliable, up to 720p.
    final formats = streaming['formats'];
    if (formats is List) {
      for (final f in formats) {
        if (f is! Map<String, dynamic>) continue;
        final mime = ((f['mimeType'] ?? f['mime']) as String?) ?? '';
        final url = f['url'] as String?;
        if (!mime.contains('video/mp4') || url == null || url.isEmpty) continue;
        final height = (f['height'] as num?)?.toInt() ?? 0;
        if (height <= 0) continue;
        options.add(StreamOption(
          label: _labelFor(f, height),
          height: height,
          url: url,
        ));
      }
    }

    // 3. Adaptive video-only formats unlock 1080p+; pair each with the best
    //    audio track available. These require PO tokens often; include them
    //    but they'll fall back if URLs 403 during playback.
    final adaptive = streaming['adaptiveFormats'];
    if (adaptive is List) {
      String? bestAudioUrl;
      int bestAudioBitrate = -1;
      for (final f in adaptive) {
        if (f is! Map<String, dynamic>) continue;
        final mime = ((f['mimeType'] ?? f['mime']) as String?) ?? '';
        final url = f['url'] as String?;
        if (url == null || url.isEmpty || !mime.contains('audio/')) continue;
        final bitrate = (f['bitrate'] as num?)?.toInt() ?? 0;
        if (bitrate > bestAudioBitrate) {
          bestAudioBitrate = bitrate;
          bestAudioUrl = url;
        }
      }
      if (bestAudioUrl != null) {
        for (final f in adaptive) {
          if (f is! Map<String, dynamic>) continue;
          final mime = ((f['mimeType'] ?? f['mime']) as String?) ?? '';
          final url = f['url'] as String?;
          if (url == null || url.isEmpty || !mime.startsWith('video/')) {
            continue;
          }
          final height = (f['height'] as num?)?.toInt() ?? 0;
          if (height <= 0) continue;
          options.add(StreamOption(
            label: _labelFor(f, height),
            height: height,
            url: url,
            audioUrl: bestAudioUrl,
          ));
        }
      }
    }

    // 4. Check playability status — if LOGIN_REQUIRED or similar, discard
    //    this client entirely so the next client is tried.
    final playabilityStatus = decoded['playabilityStatus'];
    if (playabilityStatus is Map<String, dynamic>) {
      final status = (playabilityStatus['status'] as String?) ?? '';
      if (status != 'OK' && status != '') {
        // This client returned a non-ok status (e.g., LOGIN_REQUIRED).
        // Clear any options we added and return empty so the next client is tried.
        return [];
      }
    }

    return options;
  }

  Future<List<StreamOption>> _qualitiesViaPiped(
    String videoId,
    String instance,
  ) async {
    final resp = await http
        .get(
          Uri.parse('https://$instance/streams/$videoId'),
          headers: {'Accept': 'application/json'},
        )
        .timeout(const Duration(seconds: 5));

    if (resp.statusCode != 200) return const [];

    final dynamic decoded;
    try {
      decoded = jsonDecode(resp.body);
    } catch (_) {
      return const [];
    }
    if (decoded is! Map<String, dynamic>) return const [];

    final options = <StreamOption>[];

    // Best audio track for pairing with video-only streams.
    String? bestAudioUrl;
    int bestAudioBitrate = -1;
    final audioStreams = decoded['audioStreams'];
    if (audioStreams is List) {
      for (final s in audioStreams) {
        if (s is! Map<String, dynamic>) continue;
        final url = s['url'] as String?;
        if (url == null || url.isEmpty) continue;
        final bitrate = (s['bitrate'] as num?)?.toInt() ?? 0;
        if (bitrate > bestAudioBitrate) {
          bestAudioBitrate = bitrate;
          bestAudioUrl = url;
        }
      }
    }

    final videoStreams = decoded['videoStreams'];
    if (videoStreams is List) {
      for (final s in videoStreams) {
        if (s is! Map<String, dynamic>) continue;
        final url = s['url'] as String?;
        if (url == null || url.isEmpty) continue;
        final mime = (s['mimeType'] as String?) ?? '';
        if (!mime.contains('video')) continue;
        final videoOnly = s['videoOnly'] == true;
        final label = (s['qualityLabel'] as String?) ?? '';
        final height =
            _heightFromLabel(label) ??
            ((s['quality'] as num?)?.toInt() ?? 0);
        if (height <= 0) continue;
        options.add(StreamOption(
          label: label.isEmpty ? '${height}p' : label,
          height: height,
          url: url,
          audioUrl: videoOnly ? bestAudioUrl : null,
        ));
      }
    }

    final hls = decoded['hls'];
    if (hls is String && hls.isNotEmpty) {
      options.add(StreamOption(label: 'Auto', height: 2160, url: hls, isHls: true));
    }

    return options;
  }

  static String _labelFor(Map<String, dynamic> f, int height) {
    final q = (f['qualityLabel'] as String?) ?? (f['quality'] as String?) ?? '';
    if (q.isNotEmpty) return q;
    return '${height}p';
  }

  static int? _heightFromLabel(String label) {
    final m = RegExp(r'(\d{3,4})p').firstMatch(label);
    if (m == null) return null;
    return int.tryParse(m.group(1)!);
  }
}

class StreamResolveException implements Exception {
  const StreamResolveException(this.message);
  final String message;

  @override
  String toString() => message;
}