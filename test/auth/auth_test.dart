import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:yuikal/auth/auth_service.dart';
import 'package:yuikal/data/anime_repository.dart';
import 'package:yuikal/main.dart';
import 'package:yuikal/screens/profile_screen.dart';
import 'package:yuikal/widgets/bottom_nav.dart';

import '../fakes.dart';

class FakeAuthService extends AuthService {
  FakeAuthService({
    this.configured = true,
    Session? initialSession,
  }) : _session = initialSession;

  final bool configured;
  Session? _session;
  final _controller = StreamController<AuthState>.broadcast();

  String? nextSignInError;
  SignUpResult nextSignUpResult =
      const SignUpResult(needsEmailConfirmation: true);

  @override
  bool get isConfigured => configured;

  @override
  Session? get currentSession => _session;

  @override
  User? get currentUser => _session?.user;

  @override
  Stream<AuthState> get onAuthStateChange => _controller.stream;

  @override
  Future<SignUpResult> signUp({
    required String email,
    required String password,
  }) async {
    return nextSignUpResult;
  }

  @override
  Future<String?> signIn({
    required String email,
    required String password,
  }) async {
    if (nextSignInError != null) return nextSignInError;
    final user = _makeUser(email);
    _session = Session(accessToken: 'tok', tokenType: 'bearer', user: user);
    _controller.add(AuthState(AuthChangeEvent.signedIn, _session));
    return null;
  }

  @override
  Future<void> signOut() async {
    _session = null;
    _controller.add(const AuthState(AuthChangeEvent.signedOut, null));
  }

  void dispose() => _controller.close();
}

User _makeUser(String email) => User(
      id: 'user-1',
      appMetadata: const {},
      userMetadata: const {},
      aud: 'authenticated',
      createdAt: '2026-11-29T00:00:00Z',
      email: email,
      emailConfirmedAt: '2026-11-29T00:01:00Z',
    );

void _usePhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  group('AuthService validators', () {
    test('rejects empty and malformed emails', () {
      expect(AuthService.validateEmail(''), isNotNull);
      expect(AuthService.validateEmail('not-an-email'), isNotNull);
      expect(AuthService.validateEmail('fan@yuikal.app'), isNull);
    });

    test('enforces 8-char minimum on sign-up only', () {
      expect(AuthService.validatePassword(''), isNotNull);
      expect(AuthService.validatePassword('short', isSignUp: false), isNull);
      expect(AuthService.validatePassword('short', isSignUp: true), isNotNull);
      expect(
        AuthService.validatePassword('longenough', isSignUp: true),
        isNull,
      );
    });

    test('checks password confirmation match', () {
      expect(AuthService.validateConfirmPassword('abcdef12', ''), isNotNull);
      expect(
        AuthService.validateConfirmPassword('abcdef12', 'different'),
        isNotNull,
      );
      expect(
        AuthService.validateConfirmPassword('abcdef12', 'abcdef12'),
        isNull,
      );
    });
  });

  group('Auth backend errors', () {
    test('an empty 405 becomes an actionable configuration message', () async {
      // Regression: a wrong SUPABASE_URL (for example the dashboard address)
      // answers the login POST with an empty HTTP 405. The SDK only reports
      // "Received an empty response with status code 405"; the app must say
      // what to fix instead of showing that opaque text.
      final client = SupabaseClient(
        'https://abcdefghijklmnopqrst.supabase.co',
        'sb_publishable_test',
        httpClient: MockClient((_) async => http.Response('', 405)),
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
      addTearDown(client.dispose);
      final service = AuthService(clientProvider: () => client);

      final error = await service.signIn(
        email: 'fan@yuikal.app',
        password: 'password123',
      );

      expect(error, isNotNull);
      expect(error, contains('SUPABASE_URL'));
      expect(error, contains('project URL'));
      expect(error, isNot(contains('405')));
    });

    test('a rejected API key names the key setting', () async {
      final client = SupabaseClient(
        'https://abcdefghijklmnopqrst.supabase.co',
        'sb_publishable_test',
        httpClient: MockClient(
          (_) async => http.Response(
            '{"message":"Invalid API key"}',
            401,
            headers: const {'content-type': 'application/json'},
          ),
        ),
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
      addTearDown(client.dispose);
      final service = AuthService(clientProvider: () => client);

      final error = await service.signIn(
        email: 'fan@yuikal.app',
        password: 'password123',
      );

      expect(error, contains('SUPABASE_KEY'));
    });

    test('wrong credentials still show the friendly login message', () async {
      final client = SupabaseClient(
        'https://abcdefghijklmnopqrst.supabase.co',
        'sb_publishable_test',
        httpClient: MockClient(
          (_) async => http.Response(
            '{"code":400,"error_code":"invalid_credentials",'
            '"msg":"Invalid login credentials"}',
            400,
            headers: const {'content-type': 'application/json'},
          ),
        ),
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
      addTearDown(client.dispose);
      final service = AuthService(clientProvider: () => client);

      final error = await service.signIn(
        email: 'fan@yuikal.app',
        password: 'wrong-password',
      );

      expect(error, 'Email or password is incorrect.');
    });
  });

  group('Auth flow', () {
    testWidgets('logged-out user sees LoginScreen and cannot reach MainShell',
        (tester) async {
      _usePhone(tester);
      final auth = FakeAuthService(configured: true);
      addTearDown(auth.dispose);

      await tester.pumpWidget(
        YuikalApp(
          repository: AnimeRepository([FakeSource((_) => [])]),
          auth: auth,
        ),
      );
      await _settle(tester);

      expect(find.text('Sign In'), findsWidgets);
      expect(find.byType(BottomNav), findsNothing);
    });

    testWidgets('restores existing session on app reopen', (tester) async {
      _usePhone(tester);
      final user = _makeUser('otaku@yuikal.app');
      final session =
          Session(accessToken: 'saved', tokenType: 'bearer', user: user);
      final auth = FakeAuthService(configured: true, initialSession: session);
      addTearDown(auth.dispose);

      await tester.pumpWidget(
        YuikalApp(
          repository: AnimeRepository([FakeSource((_) => [anime(1, 'Show')])]),
          auth: auth,
        ),
      );
      await _settle(tester);

      expect(find.byType(BottomNav), findsOneWidget);
      await tester.tap(
        find.descendant(of: find.byType(BottomNav), matching: find.text('Profile')),
      );
      await _settle(tester);
      expect(find.text('otaku@yuikal.app'), findsOneWidget);
      expect(find.text('Log Out'), findsOneWidget);
    });

    testWidgets('signup confirmation message, login, and logout work end-to-end',
        (tester) async {
      _usePhone(tester);
      final auth = FakeAuthService(configured: true);
      addTearDown(auth.dispose);

      await tester.pumpWidget(
        YuikalApp(
          repository: AnimeRepository([FakeSource((_) => [anime(1, 'Show')])]),
          auth: auth,
        ),
      );
      await _settle(tester);

      // Switch to Create Account
      await tester.tap(find.text('Create Account'));
      await _settle(tester);

      // Validation error on bad email
      await tester.enterText(find.byType(TextField).at(0), 'bad');
      await tester.tap(find.widgetWithText(FilledButton, 'Create Account'));
      await _settle(tester);
      expect(find.text('Please enter a valid email address.'), findsOneWidget);

      // Valid sign-up shows email confirmation message
      await tester.enterText(find.byType(TextField).at(0), 'new@yuikal.app');
      await tester.enterText(find.byType(TextField).at(1), 'password123');
      await tester.enterText(find.byType(TextField).at(2), 'password123');
      await tester.tap(find.widgetWithText(FilledButton, 'Create Account'));
      await _settle(tester);
      expect(
        find.textContaining('check new@yuikal.app for a confirmation link'),
        findsOneWidget,
      );

      // Sign-in error shows friendly message
      auth.nextSignInError = 'Email or password is incorrect.';
      await tester.enterText(find.byType(TextField).at(1), 'wrongpass');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign In'));
      await _settle(tester);
      expect(find.text('Email or password is incorrect.'), findsOneWidget);

      // Successful sign-in opens MainShell
      auth.nextSignInError = null;
      await tester.tap(find.widgetWithText(FilledButton, 'Sign In'));
      await _settle(tester);
      expect(find.byType(BottomNav), findsOneWidget);

      // Logout returns to LoginScreen
      await tester.tap(
        find.descendant(of: find.byType(BottomNav), matching: find.text('Profile')),
      );
      await _settle(tester);
      await tester.tap(find.text('Log Out'));
      await _settle(tester);
      expect(find.byType(BottomNav), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Sign In'), findsOneWidget);
    });

    testWidgets('ProfileScreen protects against logged-out access',
        (tester) async {
      _usePhone(tester);
      final auth = FakeAuthService(configured: true);
      addTearDown(auth.dispose);

      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: ProfileScreen(auth: auth))),
      );
      await _settle(tester);

      expect(
        find.text('Please sign in to view your profile.'),
        findsOneWidget,
      );
      expect(find.text('Log Out'), findsNothing);
    });
  });
}
