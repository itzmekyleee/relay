import '../../config.dart';
import '../models/channel.dart';
import '../models/playlist.dart';
import '../models/video_result.dart';
import 'youtube_api.dart';

/// Feeds for the app's content surfaces: trending, subscription uploads,
/// liked videos, playlists, watch later and music categories.
abstract final class YouTubeFeed {
  /// Trending videos. Add [videoCategoryId] (e.g. 10 = Music) for a category.
  static Future<Page<VideoResult>> mostPopular({
    int? videoCategoryId,
    int maxResults = 25,
    String? token,
    String? pageToken,
  }) async {
    final body = await _get(
      Config.youtubeVideoEndpoint,
      {
        'part': 'snippet,contentDetails',
        'chart': 'mostPopular',
        'maxResults': '$maxResults',
        if (videoCategoryId != null) 'videoCategoryId': '$videoCategoryId',
        'pageToken': ?pageToken,
      },
      token: token,
    );

    return Page<VideoResult>(
      items: _videosFromBody(body),
      nextPageToken: body['nextPageToken'] as String?,
    );
  }

  /// The signed-in user's subscriptions -> a list of [Channel]s.
  static Future<List<Channel>> subscriptions({
    required String token,
    int maxResults = 50,
  }) async {
    final body = await _get(
      Config.youtubeSubscriptionsEndpoint,
      {'part': 'snippet', 'mine': 'true', 'maxResults': '$maxResults'},
      token: token,
    );
    final items = (body['items'] as List?) ?? const [];
    return items
        .map<Channel?>((e) {
          final item = e as Map<String, dynamic>;
          final snippet = (item['snippet'] as Map<String, dynamic>?) ?? const {};
          final resource =
              (snippet['resourceId'] as Map<String, dynamic>?) ?? const {};
          final id = resource['channelId'] as String? ?? '';
          if (id.isEmpty) return null;
          final thumbs = (snippet['thumbnails'] as Map<String, dynamic>?) ?? const {};
          return Channel(
            id: id,
            title: snippet['title'] as String? ?? 'Channel',
            thumbnailUrl: _thumbUrl(thumbs),
          );
        })
        .whereType<Channel>()
        .toList();
  }

  /// Recent uploads for a single channel. Uses the channel's "uploads"
  /// playlist to stay cheap on quota (search is 100x costlier).
  static Future<List<VideoResult>> channelUploads({
    required String channelId,
    required String token,
    int maxResults = 20,
  }) async {
    final channelBody = await _get(
      Config.youtubeChannelsEndpoint,
      {'part': 'contentDetails', 'id': channelId},
      token: token,
    );
    final channelItems = (channelBody['items'] as List?) ?? const [];
    if (channelItems.isEmpty) return const [];
    final first = channelItems.first as Map<String, dynamic>;
    final details = (first['contentDetails'] as Map<String, dynamic>?) ?? const {};
    final playlists = (details['relatedPlaylists'] as Map<String, dynamic>?) ?? const {};
    final uploadsId = playlists['uploads'] as String?;
    if (uploadsId == null || uploadsId.isEmpty) return const [];

    return _playlistVideos(
      playlistId: uploadsId,
      token: token,
      maxResults: maxResults,
    );
  }

  /// A combined feed of recent uploads from all your subscriptions, driven by
  /// the `activities?home=true` endpoint (1 quota unit per item).
  static Future<List<VideoResult>> latestFromSubscriptions({
    required String token,
    int maxResults = 50,
  }) async {
    final body = await _get(
      Config.youtubeActivitiesEndpoint,
      {'part': 'snippet', 'home': 'true', 'maxResults': '$maxResults'},
      token: token,
    );
    final items = (body['items'] as List?) ?? const [];
    final results = <VideoResult>[];
    for (final e in items.cast<Map<String, dynamic>>()) {
      final content =
          (e['contentDetails'] as Map<String, dynamic>?) ?? const {};
      final upload = (content['upload'] as Map<String, dynamic>?) ?? const {};
      final videoId = upload['videoId'] as String?;
      if (videoId == null || videoId.isEmpty) continue;
      final snippet = (e['snippet'] as Map<String, dynamic>?) ?? const {};
      results.add(YouTubeApi.fromSnippet(videoId, snippet));
    }
    return results;
  }

  /// Videos the signed-in user has liked.
  static Future<List<VideoResult>> likedVideos({
    required String token,
    int maxResults = 50,
  }) async {
    final body = await _get(
      Config.youtubeVideoEndpoint,
      {'part': 'snippet,contentDetails', 'myRating': 'like', 'maxResults': '$maxResults'},
      token: token,
    );
    return _videosFromBody(body);
  }

  /// The signed-in user's playlists.
  static Future<List<Playlist>> myPlaylists({
    required String token,
    int maxResults = 50,
  }) async {
    final body = await _get(
      Config.youtubePlaylistsEndpoint,
      {'part': 'snippet,contentDetails', 'mine': 'true', 'maxResults': '$maxResults'},
      token: token,
    );
    final items = (body['items'] as List?) ?? const [];
    return items
        .map<Playlist?>((e) {
          final item = e as Map<String, dynamic>;
          final id = item['id'] as String? ?? '';
          if (id.isEmpty) return null;
          final snippet = (item['snippet'] as Map<String, dynamic>?) ?? const {};
          final details = (item['contentDetails'] as Map<String, dynamic>?) ?? const {};
          final thumbs = (snippet['thumbnails'] as Map<String, dynamic>?) ?? const {};
          return Playlist(
            id: id,
            title: snippet['title'] as String? ?? 'Playlist',
            thumbnailUrl: _thumbUrl(thumbs),
            itemCount: (details['itemCount'] as num?)?.toInt(),
          );
        })
        .whereType<Playlist>()
        .toList();
  }

  /// Items in the signed-in user's "Watch Later" playlist.
  static Future<List<VideoResult>> watchLater({
    required String token,
    int maxResults = 50,
  }) =>
      _playlistVideos(
        playlistId: 'WL',
        token: token,
        maxResults: maxResults,
      );

  /// Items in a given playlist (used for playlists and watch later).
  static Future<List<VideoResult>> playlistVideos({
    required String playlistId,
    required String token,
    int maxResults = 50,
  }) =>
      _playlistVideos(
        playlistId: playlistId,
        token: token,
        maxResults: maxResults,
      );

  static Future<List<VideoResult>> _playlistVideos({
    required String playlistId,
    required String token,
    int maxResults = 50,
  }) async {
    final body = await _get(
      Config.youtubePlaylistItemsEndpoint,
      {'part': 'snippet', 'playlistId': playlistId, 'maxResults': '$maxResults'},
      token: token,
    );
    final items = (body['items'] as List?) ?? const [];
    return items
        .map<VideoResult?>((e) {
          final item = e as Map<String, dynamic>;
          final snippet = (item['snippet'] as Map<String, dynamic>?) ?? const {};
          final resource =
              (snippet['resourceId'] as Map<String, dynamic>?) ?? const {};
          final videoId = resource['videoId'] as String?;
          if (videoId == null || videoId.isEmpty) return null;
          return YouTubeApi.fromSnippet(videoId, snippet);
        })
        .whereType<VideoResult>()
        .toList();
  }

  static Future<Map<String, dynamic>> _get(
    String url,
    Map<String, String> query, {
    String? token,
  }) =>
      YouTubeApi.getJson(url, query, token: token);

  static List<VideoResult> _videosFromBody(Map<String, dynamic> body) {
    final items = (body['items'] as List?) ?? const [];
    return items
        .map<VideoResult?>((e) {
          final item = e as Map<String, dynamic>;
          final id = item['id'] as String? ?? '';
          if (id.isEmpty) return null;
          final snippet = (item['snippet'] as Map<String, dynamic>?) ?? const {};
          final result = YouTubeApi.fromSnippet(id, snippet);
          final details =
              (item['contentDetails'] as Map<String, dynamic>?) ?? const {};
          final iso = details['duration'] as String?;
          return VideoResult(
            videoId: id,
            title: result.title,
            channelName: result.channelName,
            thumbnailUrl: result.thumbnailUrl,
            duration: iso == null
                ? null
                : YouTubeApi.parseIso8601Duration(iso),
          );
        })
        .whereType<VideoResult>()
        .toList();
  }

  static String _thumbUrl(Map<String, dynamic> thumbs) {
    for (final e in ['high', 'medium', 'default']) {
      final t = thumbs[e];
      if (t is Map) {
        final url = t['url'];
        if (url is String && url.isNotEmpty) return url;
      }
    }
    return '';
  }
}