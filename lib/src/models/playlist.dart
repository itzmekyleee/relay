/// A YouTube playlist (yours, via OAuth).
class Playlist {
  const Playlist({
    required this.id,
    required this.title,
    this.thumbnailUrl = '',
    this.itemCount,
  });

  final String id;
  final String title;
  final String thumbnailUrl;
  final int? itemCount;
}