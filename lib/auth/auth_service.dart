import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/supabase/supabase_client.dart';

/// Result of a sign-up attempt.
class SignUpResult {
  const SignUpResult({this.error, this.needsEmailConfirmation = false});

  final String? error;
  final bool needsEmailConfirmation;

  bool get isSuccess => error == null;
}

/// Thin wrapper around Supabase Auth.
///
/// All auth calls in the app go through here — screens never import the
/// Supabase SDK directly. This keeps mocking easy and the SDK swappable.
class AuthService {
  AuthService({SupabaseClient? Function()? clientProvider})
      : _clientProvider = clientProvider ?? _defaultClientProvider;

  final SupabaseClient? Function() _clientProvider;

  static SupabaseClient? _defaultClientProvider() => supabaseClient;

  SupabaseClient? get _client => _clientProvider();

  /// True when Supabase was initialised with credentials.
  bool get isConfigured => _client != null;

  /// The current signed-in user, or null.
  User? get currentUser => _client?.auth.currentUser;

  /// The current active session (restored automatically on app start), or null.
  Session? get currentSession => _client?.auth.currentSession;

  /// True when a user is signed in.
  bool get isSignedIn => currentUser != null;

  /// Stream of auth state changes. Emits on sign-in, sign-out, token refresh.
  /// Emits nothing when Supabase is not initialised.
  Stream<AuthState> get onAuthStateChange {
    final client = _client;
    if (client == null) return const Stream.empty();
    return client.auth.onAuthStateChange;
  }

  /// Sign up with email and password.
  ///
  /// When email confirmation is enabled on the project, [needsEmailConfirmation]
  /// will be `true` and the user must confirm their email before signing in.
  Future<SignUpResult> signUp({
    required String email,
    required String password,
  }) async {
    final client = _client;
    if (client == null) {
      return const SignUpResult(
        error: 'Supabase is not configured on this build.',
      );
    }
    try {
      final response = await client.auth.signUp(
        email: email.trim(),
        password: password,
      );
      return SignUpResult(needsEmailConfirmation: response.session == null);
    } on AuthException catch (e) {
      return SignUpResult(error: _friendlyError(e));
    } catch (_) {
      return const SignUpResult(
        error: 'Something went wrong. Please try again.',
      );
    }
  }

  /// Sign in with email and password.
  ///
  /// Returns null on success, or a plain English error string.
  Future<String?> signIn({
    required String email,
    required String password,
  }) async {
    final client = _client;
    if (client == null) return 'Supabase is not configured on this build.';
    try {
      await client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      return null;
    } on AuthException catch (e) {
      return _friendlyError(e);
    } catch (_) {
      return 'Something went wrong. Please try again.';
    }
  }

  /// Sign out the current user.
  Future<void> signOut() async {
    try {
      await _client?.auth.signOut();
    } catch (_) {
      // Ignore sign-out errors — the local session is cleared regardless.
    }
  }

  /// Validates an email address. Returns an error string or null if valid.
  static String? validateEmail(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return 'Please enter your email address.';
    final emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
    if (!emailPattern.hasMatch(trimmed)) {
      return 'Please enter a valid email address.';
    }
    return null;
  }

  /// Validates a password. Returns an error string or null if valid.
  static String? validatePassword(String value, {bool isSignUp = false}) {
    if (value.isEmpty) return 'Please enter your password.';
    if (isSignUp && value.length < 8) {
      return 'Password must be at least 8 characters.';
    }
    return null;
  }

  /// Validates password confirmation on sign-up.
  static String? validateConfirmPassword(String password, String confirm) {
    if (confirm.isEmpty) return 'Please confirm your password.';
    if (confirm != password) return 'Passwords do not match.';
    return null;
  }

  /// Maps Supabase error messages to plain English.
  static String _friendlyError(AuthException e) {
    final msg = e.message.toLowerCase();
    // The login POST reached something that is not the project's Auth API.
    // A dashboard or website address answers it with an empty 404/405, which
    // the SDK reports only as "Received an empty response with status code N".
    final status = e.statusCode;
    if (status == '405' ||
        status == '404' ||
        status == '301' ||
        status == '302') {
      return 'The app cannot reach its backend. SUPABASE_URL must be the '
          'Supabase project URL (https://<project-ref>.supabase.co), not the '
          'dashboard or a website address.';
    }
    if (msg.contains('invalid api key') || msg.contains('no api key found')) {
      return 'The backend rejected this build\'s key. SUPABASE_KEY must be the '
          'project\'s publishable key.';
    }
    if (msg.contains('invalid login') || msg.contains('invalid credentials')) {
      return 'Email or password is incorrect.';
    }
    if (msg.contains('email not confirmed')) {
      return 'Please confirm your email before signing in. Check your inbox for the verification link.';
    }
    if (msg.contains('user already registered') ||
        msg.contains('already been registered')) {
      return 'An account with this email already exists.';
    }
    if (msg.contains('password should be')) {
      return 'Password must be at least 8 characters.';
    }
    if (msg.contains('rate limit') || msg.contains('too many requests')) {
      return 'Too many attempts. Please wait a moment and try again.';
    }
    if (msg.contains('network') || msg.contains('connection')) {
      return 'No internet connection. Please check your network.';
    }
    return e.message;
  }
}

/// Singleton instance used throughout the app.
final authService = AuthService();
