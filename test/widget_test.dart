import 'package:flutter_test/flutter_test.dart';

import 'package:relay/src/models/video_result.dart';
import 'package:relay/src/services/player_queue.dart';
import 'package:relay/src/services/youtube_api.dart';

VideoResult _video(String id, {String title = 'Track'}) {
  return VideoResult(
    videoId: id,
    title: title,
    channelName: 'Channel',
    thumbnailUrl: '',
  );
}

void main() {
  group('VideoResult.thumbnail', () {
    test('uses provided thumbnail when present', () {
      const v = VideoResult(
        videoId: 'abc',
        title: 't',
        channelName: 'c',
        thumbnailUrl: 'https://example.com/thumb.jpg',
      );
      expect(v.thumbnail, 'https://example.com/thumb.jpg');
    });

    test('falls back to mqdefault when thumbnail is empty', () {
      final v = _video('abc');
      expect(v.thumbnail, 'https://i.ytimg.com/vi/abc/mqdefault.jpg');
    });
  });

  group('PlayerQueue', () {
    test('empty queue reports empty state', () {
      final q = PlayerQueue();
      expect(q.isEmpty, isTrue);
      expect(q.current, isNull);
      expect(q.hasNext, isFalse);
      expect(q.hasPrevious, isFalse);
    });

    test('playNow starts the queue when empty', () {
      final q = PlayerQueue();
      final idx = q.playNow(_video('a'));
      expect(idx, 0);
      expect(q.current?.videoId, 'a');
      expect(q.length, 1);
    });

    test('playNow inserts after current and becomes current', () {
      final q = PlayerQueue();
      q.playNow(_video('a'));
      q.playNow(_video('b'));
      expect(q.current?.videoId, 'b');
      expect(q.length, 2);
    });

    test('addToUpNext inserts after current without playing it', () {
      final q = PlayerQueue();
      q.playNow(_video('a'));
      final idx = q.addToUpNext(_video('b'));
      expect(idx, 1);
      // Current is still 'a'.
      expect(q.current?.videoId, 'a');
      expect(q.items[1].videoId, 'b');
    });

    test('next advances through the queue', () {
      final q = PlayerQueue();
      q.playNow(_video('a'));
      q.addToUpNext(_video('b'));
      q.addToUpNext(_video('c'));
      expect(q.next()?.videoId, 'b');
      expect(q.next()?.videoId, 'c');
      expect(q.next(), isNull);
    });

    test('jumpTo plays the requested index', () {
      final q = PlayerQueue();
      q.playNow(_video('a'));
      q.addToUpNext(_video('b'));
      q.addToUpNext(_video('c'));
      expect(q.jumpTo(2)?.videoId, 'c');
      expect(q.next(), isNull);
    });

    test('removeAt fixes up the current index', () {
      final q = PlayerQueue();
      q.playNow(_video('a'));
      q.addToUpNext(_video('b'));
      q.addToUpNext(_video('c'));
      // Current is 'a' (index 0). Remove 'c' at index 2.
      q.removeAt(2);
      expect(q.length, 2);
      expect(q.current?.videoId, 'a');
      // Remove current, should advance to next.
      q.removeAt(0);
      expect(q.current?.videoId, 'b');
    });

    test('clear empties the queue', () {
      final q = PlayerQueue();
      q.playNow(_video('a'));
      q.clear();
      expect(q.isEmpty, isTrue);
      expect(q.current, isNull);
    });
  });

  group('YouTubeApi parsing', () {
    test('parses ISO 8601 durations', () {
      expect(YouTubeApi.parseIso8601Duration('PT1H2M3S'), const Duration(hours: 1, minutes: 2, seconds: 3));
      expect(YouTubeApi.parseIso8601Duration('PT4M20S'), const Duration(minutes: 4, seconds: 20));
      expect(YouTubeApi.parseIso8601Duration('PT45S'), const Duration(seconds: 45));
      expect(YouTubeApi.parseIso8601Duration('PT2H'), const Duration(hours: 2));
      expect(YouTubeApi.parseIso8601Duration('nonsense'), isNull);
    });

    test('builds a result from a search item, picking the best thumbnail', () {
      final item = {
        'id': {'videoId': 'abc123'},
        'snippet': {
          'title': 'My Video',
          'channelTitle': 'Some Channel',
          'thumbnails': {
            'default': {'url': 'https://i.ytimg.com/vi/abc123/default.jpg'},
            'medium': {'url': 'https://i.ytimg.com/vi/abc123/mqdefault.jpg'},
          },
        },
      };
      final r = YouTubeApi.fromSearchItem(item);
      expect(r.videoId, 'abc123');
      expect(r.title, 'My Video');
      expect(r.channelName, 'Some Channel');
      expect(r.thumbnailUrl, 'https://i.ytimg.com/vi/abc123/mqdefault.jpg');
    });
  });
}