/// App-wide configuration for the YouTube player.
///
/// Sensitive values are **not** committed to the repository. They are supplied
/// at build/run time via `--dart-define-from-file=secrets.json` (see README
/// and `secrets.example.json`):
///
///   flutter run --dart-define-from-file=secrets.json
///   flutter build apk --release --dart-define-from-file=secrets.json
///
/// [youtubeApiKey] is a free Google Cloud "API key" used to call the YouTube
/// Data API v3 search/feed endpoints:
///   https://console.cloud.google.com/apis/credentials
///
/// [googleWebClientId] is the OAuth 2.0 "Web application" client ID from the
/// same Google Cloud project. It is used by Google Sign-In to obtain an access
/// token so Relay can read your subscriptions, liked videos, playlists and
/// watch later. You also need an "Android" OAuth client ID registered for
/// `com.turno.relay` with your debug keystore SHA-1 (see README).
abstract final class Config {
  /// Public YouTube Data API v3 key (no billing required for search).
  static const String youtubeApiKey = String.fromEnvironment('YOUTUBE_API_KEY');

  /// OAuth 2.0 Web client ID for Google Sign-In.
  ///
  /// Must be configured by passing `--dart-define-from-file=secrets.json`
  /// at build/run time (see README and secrets.example.json).
  static const String googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue: '',
  );

  /// YouTube InnerTube API key used for native stream resolution.
  static const String innerTubeApiKey = String.fromEnvironment(
    'INNERTUBE_API_KEY',
  );

  static const String youtubeSearchEndpoint =
      'https://www.googleapis.com/youtube/v3/search';
  static const String youtubeVideoEndpoint =
      'https://www.googleapis.com/youtube/v3/videos';
  static const String youtubeSubscriptionsEndpoint =
      'https://www.googleapis.com/youtube/v3/subscriptions';
  static const String youtubeChannelsEndpoint =
      'https://www.googleapis.com/youtube/v3/channels';
  static const String youtubePlaylistsEndpoint =
      'https://www.googleapis.com/youtube/v3/playlists';
  static const String youtubePlaylistItemsEndpoint =
      'https://www.googleapis.com/youtube/v3/playlistItems';
  static const String youtubeActivitiesEndpoint =
      'https://www.googleapis.com/youtube/v3/activities';

  /// Max results returned per search.
  static const int searchLimit = 25;

  /// YouTube's "Music" video category id.
  static const int musicCategoryId = 10;

  /// OAuth scopes requested at sign-in.
  ///
  /// Basic profile info (name, email, photo) already comes from the Google
  /// Sign-In ID token, so only the YouTube Data API scope is requested here.
  static const List<String> googleSignInScopes = [
    'https://www.googleapis.com/auth/youtube.readonly',
  ];
}
