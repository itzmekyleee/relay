import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/video_result.dart';

/// A single entry in the in-app play history.
@immutable
class HistoryEntry {
  const HistoryEntry({
    required this.videoId,
    required this.title,
    required this.channelName,
    required this.thumbnailUrl,
    this.durationSeconds,
    required this.playedAtMillis,
  });

  final String videoId;
  final String title;
  final String channelName;
  final String thumbnailUrl;
  final int? durationSeconds;
  final int playedAtMillis;

  VideoResult toVideo() => VideoResult(
    videoId: videoId,
    title: title,
    channelName: channelName,
    thumbnailUrl: thumbnailUrl,
    duration: durationSeconds == null
        ? null
        : Duration(seconds: durationSeconds!),
  );

  Map<String, dynamic> toJson() => {
    'videoId': videoId,
    'title': title,
    'channelName': channelName,
    'thumbnailUrl': thumbnailUrl,
    if (durationSeconds != null) 'durationSeconds': durationSeconds,
    'playedAt': playedAtMillis,
  };

  static HistoryEntry fromJson(Map<String, dynamic> json) => HistoryEntry(
    videoId: json['videoId'] as String? ?? '',
    title: json['title'] as String? ?? 'Untitled',
    channelName: json['channelName'] as String? ?? '',
    thumbnailUrl: json['thumbnailUrl'] as String? ?? '',
    durationSeconds: json['durationSeconds'] as int?,
    playedAtMillis: (json['playedAt'] as num?)?.toInt() ?? 0,
  );
}

/// Persists the app's own play history (the YouTube Data API does not expose a
/// user's watch history, so we track what is played inside Relay).
class HistoryService extends ChangeNotifier {
  static const String _storageKey = 'relay_play_history';
  static const int _maxEntries = 200;

  final SharedPreferencesAsync _prefs;
  List<HistoryEntry> _entries = [];

  HistoryService({SharedPreferencesAsync? prefs})
    : _prefs = prefs ?? SharedPreferencesAsync();

  bool _loaded = false;
  bool get isLoaded => _loaded;

  List<HistoryEntry> get entries => List.unmodifiable(_entries);
  int get length => _entries.length;

  /// Loads persisted history from disk (called once at startup).
  Future<void> load() async {
    try {
      final raw = await _prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final list = jsonDecode(raw) as List<dynamic>;
        _entries = list
            .map((e) => HistoryEntry.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {
      _entries = [];
    }
    _loaded = true;
    notifyListeners();
  }

  /// Records a play at the top of the list, de-duplicating by video id.
  Future<void> record(VideoResult video) async {
    _entries.removeWhere((e) => e.videoId == video.videoId);
    _entries.insert(
      0,
      HistoryEntry(
        videoId: video.videoId,
        title: video.title,
        channelName: video.channelName,
        thumbnailUrl: video.thumbnailUrl,
        durationSeconds: video.duration?.inSeconds,
        playedAtMillis: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    if (_entries.length > _maxEntries) {
      _entries = _entries.sublist(0, _maxEntries);
    }
    notifyListeners();
    await _persist();
  }

  /// Removes a single entry.
  Future<void> removeAt(int index) async {
    if (index < 0 || index >= _entries.length) return;
    _entries.removeAt(index);
    notifyListeners();
    await _persist();
  }

  /// Clears the entire history.
  Future<void> clear() async {
    _entries = [];
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() async {
    try {
      final encoded = jsonEncode(_entries.map((e) => e.toJson()).toList());
      await _prefs.setString(_storageKey, encoded);
    } catch (_) {}
  }
}