import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../config.dart';

/// Manages Google Sign-In and exposes an OAuth access token used to call
/// personal YouTube Data API endpoints.
class AuthService extends ChangeNotifier {
  AuthService() {
    GoogleSignIn.instance.authenticationEvents.listen(_handleEvent);
  }

  GoogleSignInAccount? _account;
  String? _accessToken;

  GoogleSignInAccount? get account => _account;
  bool get isSignedIn => _account != null;
  String? get accessToken => _accessToken;

  bool get _configured {
    final v = Config.googleWebClientId.trim();
    return v.isNotEmpty && v != 'YOUR_GOOGLE_WEB_CLIENT_ID';
  }

  static Future<void> _initializeOnce() async {
    final v = Config.googleWebClientId.trim();
    final clientId =
        (v.isEmpty || v == 'YOUR_GOOGLE_WEB_CLIENT_ID') ? null : v;
    await GoogleSignIn.instance.initialize(
      clientId: clientId,
      serverClientId: clientId,
    );
  }

  void _handleEvent(GoogleSignInAuthenticationEvent event) {
    if (event is GoogleSignInAuthenticationEventSignOut) {
      _account = null;
      _accessToken = null;
      notifyListeners();
    } else if (event is GoogleSignInAuthenticationEventSignIn) {
      _account = event.user;
      notifyListeners();
    }
  }

  /// Attempts a silent restore of a previous session at startup. Only marks the
  /// user as signed in if we were also able to obtain a working access token.
  Future<void> init() async {
    if (!_configured) return;
    try {
      await _initializeOnce();
      final account = await GoogleSignIn.instance
          .attemptLightweightAuthentication()
          ?.catchError((Object _) => null);
      if (account == null) return;
      final token = await _requestAccessToken(account);
      if (token == null) return;
      _account = account;
      _accessToken = token;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> signIn() async {
    if (!_configured) {
      throw AuthException(
        'Google Sign-In is not configured.\n'
        'Add your OAuth Web client ID in lib/config.dart (see README).',
      );
    }
    try {
      await _initializeOnce();
      final account = await GoogleSignIn.instance.authenticate();
      final token = await _requestAccessToken(account);
      if (token == null) {
        throw const AuthException(
          'Signed in with Google, but Google did not grant YouTube access.\n'
          'Open the Google consent screen for this project and make sure the '
          'YouTube Data API scope is enabled, then sign in again.',
        );
      }
      _account = account;
      _accessToken = token;
      notifyListeners();
    } on GoogleSignInException catch (e) {
      final detail = e.description?.trim() ?? '';
      throw AuthException(
        'Google Sign-In error: ${e.code.name}'
        '${detail.isEmpty ? '' : '\n$detail'}',
      );
    } on AuthException {
      rethrow;
    } on Exception {
      throw const AuthException(
        'Sign-in failed. Check your network connection and Google account, '
        'then try again.',
      );
    }
  }

  /// Requests an access token covering [Config.googleSignInScopes]. Returns
  /// null if the scopes could not be granted.
  Future<String?> _requestAccessToken(GoogleSignInAccount account) async {
    final client = account.authorizationClient;
    try {
      final authz =
          await client.authorizationForScopes(Config.googleSignInScopes) ??
          await client.authorizeScopes(Config.googleSignInScopes);
      return authz.accessToken;
    } catch (error) {
      debugPrint('Relay: authorization scopes failed -> $error');
      return null;
    }
  }

  Future<void> signOut() async {
    await GoogleSignIn.instance.signOut();
    _account = null;
    _accessToken = null;
    notifyListeners();
  }
}

class AuthException implements Exception {
  const AuthException(this.message);
  final String message;

  @override
  String toString() => message;
}