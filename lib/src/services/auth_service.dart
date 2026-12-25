import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../config.dart';

/// Manages Google Sign-In and exposes an OAuth access token used to call
/// personal YouTube Data API endpoints.
class AuthService extends ChangeNotifier {
  AuthService() {
    _authEventSubscription = GoogleSignIn.instance.authenticationEvents.listen(
      _handleEvent,
      // Authentication errors are also thrown from the method that triggered
      // them; swallow the duplicate stream error so it is not reported as an
      // unhandled async error.
      onError: (Object error) {
        debugPrint('Relay: Google authentication event error -> $error');
      },
    );
  }

  static Future<void>? _initializeFuture;
  Future<void> _queue = Future<void>.value();
  late final StreamSubscription<GoogleSignInAuthenticationEvent>
  _authEventSubscription;

  GoogleSignInAccount? _account;
  String? _accessToken;
  bool _disposed = false;

  GoogleSignInAccount? get account => _account;
  bool get isSignedIn => _account != null && _accessToken != null;
  String? get accessToken => _accessToken;

  /// The configured Web OAuth client ID, or null if it is missing/placeholder.
  static String? get _clientId {
    final value = Config.googleWebClientId.trim();
    if (value.isEmpty || value.contains('YOUR_')) return null;
    return value;
  }

  static bool get _configured => _clientId != null;

  /// Initializes the platform sign-in plugin exactly once per process and
  /// returns the same future to every caller.
  static Future<void> _ensureInitialized() async {
    final existing = _initializeFuture;
    if (existing != null) {
      await existing;
      return;
    }
    final clientId = _clientId;
    if (clientId == null) {
      throw const AuthException(
        'Google Sign-In is not configured.\n'
        'Set GOOGLE_WEB_CLIENT_ID in secrets.json, then run/build with '
        '--dart-define-from-file=secrets.json (see README).',
      );
    }
    final future = GoogleSignIn.instance.initialize(serverClientId: clientId);
    _initializeFuture = future;
    try {
      await future;
    } catch (_) {
      if (identical(_initializeFuture, future)) _initializeFuture = null;
      rethrow;
    }
  }

  /// Runs [action] after any previous authentication operation has finished,
  /// so startup restore and interactive sign-in never overlap.
  Future<T> _serialize<T>(Future<T> Function() action) {
    final previous = _queue;
    final gate = Completer<void>();
    _queue = gate.future;
    return previous.then((_) => action()).whenComplete(gate.complete);
  }

  void _handleEvent(GoogleSignInAuthenticationEvent event) {
    if (event is GoogleSignInAuthenticationEventSignOut) {
      // Sign-in events are intentionally ignored: an account is only marked
      // signed in once we also hold a YouTube access token.
      _account = null;
      _accessToken = null;
      if (!_disposed) notifyListeners();
    }
  }

  /// Attempts a silent restore of a previous session at startup. Only marks the
  /// user as signed in if we were also able to obtain an access token without
  /// showing any consent UI.
  Future<void> init() async {
    if (!_configured) return;
    await _serialize(() async {
      try {
        await _ensureInitialized();
        final accountFuture = GoogleSignIn.instance
            .attemptLightweightAuthentication();
        if (accountFuture == null) return;
        final account = await accountFuture;
        if (account == null) return;

        final authz = await account.authorizationClient.authorizationForScopes(
          Config.googleSignInScopes,
        );
        if (authz == null) return;
        if (_disposed) return;

        _account = account;
        _accessToken = authz.accessToken;
        notifyListeners();
      } on GoogleSignInException catch (error) {
        debugPrint(
          'Relay: silent Google sign-in skipped -> '
          '${error.code.name}: ${error.description}',
        );
      } catch (error) {
        debugPrint('Relay: silent Google sign-in skipped -> $error');
      }
    });
  }

  /// Starts interactive Google Sign-In and requests the YouTube scope.
  ///
  /// Throws an [AuthException] with an actionable message on failure.
  Future<void> signIn() async {
    if (!_configured) {
      throw const AuthException(
        'Google Sign-In is not configured.\n'
        'Set GOOGLE_WEB_CLIENT_ID in secrets.json, then run/build with '
        '--dart-define-from-file=secrets.json (see README).',
      );
    }
    await _serialize(() async {
      if (_account != null && _accessToken != null) return;
      try {
        await _ensureInitialized();
        final account = await GoogleSignIn.instance.authenticate(
          scopeHint: Config.googleSignInScopes,
        );
        final client = account.authorizationClient;
        final authz =
            await client.authorizationForScopes(Config.googleSignInScopes) ??
            await client.authorizeScopes(Config.googleSignInScopes);
        if (_disposed) return;

        _account = account;
        _accessToken = authz.accessToken;
        notifyListeners();
      } on GoogleSignInException catch (error) {
        throw AuthException(_describeGoogleError(error));
      } on AuthException {
        rethrow;
      } catch (error) {
        debugPrint('Relay: Google sign-in failed -> $error');
        throw const AuthException(
          'Sign-in failed. Check your network connection and Google account, '
          'then try again.',
        );
      }
    });
  }

  String _describeGoogleError(GoogleSignInException error) {
    final detail = error.description?.trim() ?? '';
    final suffix = detail.isEmpty ? '' : '\n$detail';
    final headline = switch (error.code) {
      GoogleSignInExceptionCode.canceled => 'Sign-in was canceled.',
      GoogleSignInExceptionCode.interrupted =>
        'Sign-in was interrupted. Check your connection and try again.',
      GoogleSignInExceptionCode.uiUnavailable =>
        'Google Sign-In could not show its sign-in screen. Bring Relay to '
            'the foreground and try again.',
      GoogleSignInExceptionCode.clientConfigurationError =>
        'Google Sign-In is misconfigured. Make sure GOOGLE_WEB_CLIENT_ID in '
            'secrets.json is a Web OAuth client ID and rebuild with '
            '--dart-define-from-file=secrets.json.',
      GoogleSignInExceptionCode.providerConfigurationError =>
        'Google Play services rejected this app\'s sign-in configuration.\n'
            'Create an Android OAuth client for package com.turno.relay with '
            'this build\'s signing SHA-1 in the same Google Cloud project as '
            'the Web client ID.',
      GoogleSignInExceptionCode.userMismatch =>
        'The selected Google account does not match the signed-in account. '
            'Sign out and try again.',
      _ =>
        'Google Sign-In failed.\n'
            'Check that the Android OAuth client (package com.turno.relay + '
            'signing SHA-1) and Web client ID belong to the same Google Cloud '
            'project, and that your account is listed as a test user on the '
            'OAuth consent screen.',
    };
    return '$headline$suffix';
  }

  Future<void> signOut() async {
    try {
      await GoogleSignIn.instance.signOut();
    } finally {
      _account = null;
      _accessToken = null;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _authEventSubscription.cancel();
    super.dispose();
  }
}

class AuthException implements Exception {
  const AuthException(this.message);
  final String message;

  @override
  String toString() => message;
}
