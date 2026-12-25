import 'package:flutter/material.dart';

import '../services/auth_service.dart';

/// Fills the body of auth-gated tabs with a friendly call to sign in.
class SignInPrompt extends StatelessWidget {
  const SignInPrompt({
    super.key,
    required this.auth,
    required this.title,
    required this.message,
    this.onSignedIn,
  });

  final AuthService auth;
  final String title;
  final String message;

  /// Called after a successful sign-in (so the screen can refresh).
  final VoidCallback? onSignedIn;

  Future<void> _signIn(BuildContext context) async {
    try {
      await auth.signIn();
      if (!context.mounted || !auth.isSignedIn) return;
      onSignedIn?.call();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Signed in with Google'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on AuthException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sign-in failed. Please try again.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.account_circle_rounded,
              size: 56,
              color: Colors.white24,
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white54, fontSize: 14),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _signIn(context),
                icon: const Icon(Icons.g_translate, size: 22),
                label: const Text('Sign in with Google'),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black,
                  minimumSize: const Size(0, 52),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
