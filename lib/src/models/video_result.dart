/// A single YouTube video as a search result.
class VideoResult {
  const VideoResult({
    required this.videoId,
    required this.title,
    required this.channelName,
    required this.thumbnailUrl,
    this.duration,
  });

  final String videoId;
  final String title;
  final String channelName;
  final String thumbnailUrl;

  /// Parseable length in seconds; null if unknown/not yet resolved.
  final Duration? duration;

  /// The thumbnail at a usable resolution (mqdefault 320x180).
  String get thumbnail => thumbnailUrl.isEmpty
      ? 'https://i.ytimg.com/vi/$videoId/mqdefault.jpg'
      : thumbnailUrl;
}
