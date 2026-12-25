import 'package:flutter/foundation.dart';

import '../models/video_result.dart';

/// A simple in-memory session queue (no persistence).
class PlayerQueue extends ChangeNotifier {
  final List<VideoResult> _items = [];
  int? _currentIndex;

  List<VideoResult> get items => List.unmodifiable(_items);
  int? get currentIndex => _currentIndex;
  bool get isEmpty => _items.isEmpty;
  int get length => _items.length;

  VideoResult? get current =>
      (isEmpty || _currentIndex == null) ? null : _items[_currentIndex!];

  bool get hasNext =>
      currentIndex != null && _currentIndex! < _items.length - 1;
  bool get hasPrevious => currentIndex != null && _currentIndex! > 0;

  bool contains(String videoId) => _items.any((e) => e.videoId == videoId);

  int? indexOf(String videoId) {
    for (var i = 0; i < _items.length; i++) {
      if (_items[i].videoId == videoId) return i;
    }
    return null;
  }

  /// Clears the queue and returns to the empty state.
  void clear() {
    _items.clear();
    _currentIndex = null;
    notifyListeners();
  }

  /// Inserts [video] immediately after the currently playing item and makes it
  /// the new current. Returns the new current index.
  int playNow(VideoResult video) {
    if (_items.isEmpty || _currentIndex == null) {
      _items.add(video);
      _currentIndex = _items.length - 1;
    } else {
      _items.insert(_currentIndex! + 1, video);
      _currentIndex = _currentIndex! + 1;
    }
    notifyListeners();
    return _currentIndex!;
  }

  /// Appends [video] to the end of the queue without playing it ("Up Next"),
  /// so items added in succession play back in the order they were added.
  int addToUpNext(VideoResult video) {
    if (_items.isEmpty) {
      _currentIndex = 0;
    }
    _items.add(video);
    notifyListeners();
    return _items.length - 1;
  }

  /// Advances to the next queue item and returns it (or null when no next).
  VideoResult? next() {
    if (!hasNext) return null;
    _currentIndex = _currentIndex! + 1;
    notifyListeners();
    return _items[_currentIndex!];
  }

  /// Goes back to the previous queue item and returns it (or null if none).
  VideoResult? previous() {
    if (!hasPrevious) return null;
    _currentIndex = _currentIndex! - 1;
    notifyListeners();
    return _items[_currentIndex!];
  }

  /// Jumps straight to the item at [index] and returns it (or null if invalid).
  VideoResult? jumpTo(int index) {
    if (index < 0 || index >= _items.length) return null;
    _currentIndex = index;
    notifyListeners();
    return _items[index];
  }

  /// Removes the item at [index], fixing up the current index.
  VideoResult? removeAt(int index) {
    if (index < 0 || index >= _items.length) return null;
    final removed = _items.removeAt(index);

    if (_currentIndex == null) {
      notifyListeners();
      return removed;
    }

    if (index < _currentIndex!) {
      _currentIndex = _currentIndex! - 1;
    } else if (index == _currentIndex!) {
      // Removing the current item: move to the next one if possible.
      _currentIndex = _items.isEmpty
          ? null
          : (index == _items.length ? index - 1 : index);
    }
    notifyListeners();
    return removed;
  }

  /// Moves an item from [oldIndex] to [newIndex]. [newIndex] is the final
  /// insertion index (ReorderableListView `onReorderItem` semantics), keeping
  /// the current index pointing at the same logical item.
  void move(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _items.length) return;
    final item = _items.removeAt(oldIndex);
    final insertIndex = newIndex.clamp(0, _items.length);
    _items.insert(insertIndex, item);

    final cur = _currentIndex;
    if (cur == null) {
      notifyListeners();
      return;
    }
    if (cur == oldIndex) {
      _currentIndex = insertIndex;
    } else if (cur > oldIndex && cur <= insertIndex) {
      _currentIndex = cur - 1;
    } else if (cur < oldIndex && cur >= insertIndex) {
      _currentIndex = cur + 1;
    }
    notifyListeners();
  }
}