import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../config.dart';
import '../models/video_result.dart';

/// A page of results plus the token needed to fetch the next page.
class Page<T> {
  const Page({required this.items, this.nextPageToken});

  final List<T> items;
  final String? nextPageToken;
}

/// Thin client for the YouTube Data API v3.
///
/// Search and most-popular feeds only need the API key ([Config.youtubeApiKey]).
/// Personal endpoints (subscriptions, liked, playlists, watch later) take an
/// OAuth access token obtained from Google Sign-In.
class YouTubeApi {
  static const int _maxResults = Config.searchLimit;

  static String? _key() {
    final key = Config.youtubeApiKey.trim();
    if (key.isEmpty || key == '<YOUR_YOUTUBE_API_KEY>') return null;
    return key;
  }

  static Map<String, String> _headers({String? token}) => {
    if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    'Accept': 'application/json',
  };

  /// Executes a GET request and decodes the JSON body, throwing a
  /// [YouTubeApiException] on HTTP errors or malformed payloads.
  static Future<Map<String, dynamic>> _getJson(
    Uri uri, {
    String? token,
  }) async {
    final resp = await http
        .get(uri, headers: _headers(token: token))
        .timeout(const Duration(seconds: 20));
    if (resp.statusCode != 200) {
      String message = 'YouTube request failed (HTTP ${resp.statusCode}).';
      try {
        final body = jsonDecode(resp.body) as Map<String, dynamic>;
        final error = (body['error'] as Map<String, dynamic>?)?['message'];
        if (error is String && error.isNotEmpty) {
          message = 'YouTube API error: $error';
        }
      } catch (_) {}
      throw YouTubeApiException(message);
    }

    try {
      final body = jsonDecode(resp.body) as Map<String, dynamic>;
      final err = body['error'];
      if (err is Map) {
        final message = err['message'];
        throw YouTubeApiException(
          'YouTube API error: $message\n'
          'Check the API key and enable the YouTube Data API v3 in '
          'Google Cloud Console.',
        );
      }
      return body;
    } catch (e) {
      if (e is YouTubeApiException) rethrow;
      throw const YouTubeApiException('Unexpected response from YouTube.');
    }
  }

  /// Public helper for other services: performs a GET against [endpoint] with
  /// [query], attaching the API key when no OAuth [token] is present.
  static Future<Map<String, dynamic>> getJson(
    String endpoint,
    Map<String, String> query, {
    String? token,
  }) {
    final uri = _endpoint(endpoint, query, token);
    return _getJson(uri, token: token);
  }

  /// Builds an endpoint URI, attaching the API key when no token is given.
  static Uri _endpoint(String url, Map<String, String> query, String? token) {
    final params = <String, String>{...query};
    if (token == null || token.isEmpty) {
      final key = _key();
      if (key != null) params['key'] = key;
    }
    return Uri.parse(url).replace(queryParameters: params);
  }

  /// Search for videos. Set [videoCategoryId] (e.g. 10 = Music) to restrict
  /// results to a category, and [videoDuration] to `short`/`medium`/`long`.
  static Future<Page<VideoResult>> searchPage(
    String query, {
    String? token,
    int? videoCategoryId,
    String? videoDuration,
    int maxResults = _maxResults,
    String? pageToken,
  }) async {
    if (token == null || token.isEmpty) {
      if (_key() == null) {
        throw YouTubeApiException(
          'YouTube API key is not configured.\n'
          'Add it in lib/config.dart (see README for how to get one).',
        );
      }
    }

    final uri = _endpoint(
      Config.youtubeSearchEndpoint,
      {
        'part': 'snippet',
        'type': 'video',
        'maxResults': '$maxResults',
        'q': query,
        'videoCategoryId': ?videoCategoryId?.toString(),
        'videoDuration': ?videoDuration,
        'pageToken': ?pageToken,
      },
      token,
    );

    final body = await _getJson(uri, token: token);
    final items = (body['items'] as List?) ?? const [];
    final results = items
        .map((e) => fromSearchItem(e as Map<String, dynamic>))
        .where((r) => r.videoId.isNotEmpty)
        .toList();

    if (results.isNotEmpty) {
      // Best-effort duration enrichment; failures here must not break search.
      try {
        await _attachDurations(results, token: token);
      } catch (_) {}
    }

    return Page<VideoResult>(
      items: results,
      nextPageToken: body['nextPageToken'] as String?,
    );
  }

  /// Convenience: runs [searchPage] and returns just the first page of items.
  static Future<List<VideoResult>> search(
    String query, {
    String? token,
    int? videoCategoryId,
    String? videoDuration,
    int maxResults = _maxResults,
  }) async {
    final page = await searchPage(
      query,
      token: token,
      videoCategoryId: videoCategoryId,
      videoDuration: videoDuration,
      maxResults: maxResults,
    );
    return page.items;
  }

  /// Builds a [VideoResult] from a "search"-style item.
  static VideoResult fromSearchItem(Map<String, dynamic> item) {
    final id = (item['id'] as Map<String, dynamic>?)?['videoId'] as String? ?? '';
    return fromSnippet(id, (item['snippet'] as Map<String, dynamic>?) ?? const {});
  }

  /// Builds a [VideoResult] from an item whose id is [videoId] directly.
  static VideoResult fromSnippet(
    String videoId,
    Map<String, dynamic> snippet,
  ) {
    final thumbnails = (snippet['thumbnails'] as Map<String, dynamic>?) ?? const {};
    String thumbnailUrl = '';
    for (final e in ['high', 'medium', 'default']) {
      final t = thumbnails[e];
      if (t is Map) {
        final url = t['url'];
        if (url is String && url.isNotEmpty) {
          thumbnailUrl = url;
          break;
        }
      }
    }

    return VideoResult(
      videoId: videoId,
      title: (snippet['title'] as String?) ?? 'Untitled',
      channelName: (snippet['channelTitle'] as String?) ?? '',
      thumbnailUrl: thumbnailUrl,
    );
  }

  static Future<void> _attachDurations(
    List<VideoResult> results, {
    String? token,
  }) async {
    final ids = results.map((r) => r.videoId).join(',');
    final uri = _endpoint(
      Config.youtubeVideoEndpoint,
      {'part': 'contentDetails', 'id': ids},
      token,
    );
    final body = await _getJson(uri, token: token);

    final items = (body['items'] as List?) ?? const [];
    final durations = <String, Duration>{};
    for (final item in items.cast<Map<String, dynamic>>()) {
      final id = item['id'] as String?;
      final details =
          (item['contentDetails'] as Map<String, dynamic>?) ?? const {};
      final iso = details['duration'] as String?;
      if (id == null || iso == null) continue;
      final d = parseIso8601Duration(iso);
      if (d != null) durations[id] = d;
    }
    for (var i = 0; i < results.length; i++) {
      results[i] = VideoResult(
        videoId: results[i].videoId,
        title: results[i].title,
        channelName: results[i].channelName,
        thumbnailUrl: results[i].thumbnailUrl,
        duration: durations[results[i].videoId],
      );
    }
  }

  /// Parses an ISO 8601 duration (e.g. "PT1H2M3S") to a [Duration].
  static Duration? parseIso8601Duration(String input) {
    final m = RegExp(
      r'^PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?$',
    ).firstMatch(input.toUpperCase());
    if (m == null) return null;
    final h = int.tryParse(m.group(1) ?? '') ?? 0;
    final min = int.tryParse(m.group(2) ?? '') ?? 0;
    final s = int.tryParse(m.group(3) ?? '') ?? 0;
    return Duration(hours: h, minutes: min, seconds: s);
  }
}

class YouTubeApiException implements Exception {
  const YouTubeApiException(this.message);
  final String message;

  @override
  String toString() => message;
}
