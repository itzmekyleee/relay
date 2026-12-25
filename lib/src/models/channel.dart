/// A YouTube channel, as returned by the subscriptions list.
class Channel {
  const Channel({
    required this.id,
    required this.title,
    this.thumbnailUrl = '',
  });

  final String id;
  final String title;

  /// Channel avatar URL; empty when the API omitted it.
  final String thumbnailUrl;

  String get thumbnail => thumbnailUrl.isEmpty
      ? 'https://yt3.googleusercontent.com/' // graceful fallback (badge/placeholder)
      : thumbnailUrl;
}