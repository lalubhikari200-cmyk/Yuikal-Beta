import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:yuikal/data/supabase/supabase_config.dart';

/// Builds an unsigned JWT with the given `role` claim, like the legacy
/// Supabase anon/service_role keys.
String _jwt(String role) {
  String encode(Map<String, dynamic> value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  return '${encode({'alg': 'HS256', 'typ': 'JWT'})}.'
      '${encode({'role': role})}.signature';
}

void main() {
  group('SupabaseConfig.resolve', () {
    test('returns null when the build has no credentials', () {
      expect(SupabaseConfig.resolve(rawUrl: '', rawKey: ''), isNull);
      expect(
        SupabaseConfig.resolve(rawUrl: 'https://abc.supabase.co', rawKey: ''),
        isNull,
      );
      expect(
        SupabaseConfig.resolve(rawUrl: '  ', rawKey: 'sb_publishable_x'),
        isNull,
      );
    });

    test('trims whitespace and newlines from both values', () {
      final config = SupabaseConfig.resolve(
        rawUrl: '  https://abcdefghijklmnopqrst.supabase.co\n',
        rawKey: ' sb_publishable_test \n',
      );
      expect(config, isNotNull);
      expect(config!.url, 'https://abcdefghijklmnopqrst.supabase.co');
      expect(config.key, 'sb_publishable_test');
    });

    test('accepts the legacy publishable-key define name in main.dart', () {
      // main.dart falls back to SUPABASE_PUBLISHABLE_KEY when SUPABASE_KEY is
      // empty; resolve only cares about the value it receives.
      final config = SupabaseConfig.resolve(
        rawUrl: 'https://abcdefghijklmnopqrst.supabase.co',
        rawKey: 'sb_publishable_test',
      );
      expect(config!.key, 'sb_publishable_test');
    });

    test('keeps a canonical project URL unchanged', () {
      expect(
        SupabaseConfig.normalizeUrl('https://abcdefghijklmnopqrst.supabase.co'),
        'https://abcdefghijklmnopqrst.supabase.co',
      );
    });

    test('removes trailing slashes', () {
      expect(
        SupabaseConfig.normalizeUrl(
          'https://abcdefghijklmnopqrst.supabase.co/',
        ),
        'https://abcdefghijklmnopqrst.supabase.co',
      );
      expect(
        SupabaseConfig.normalizeUrl(
          'https://abcdefghijklmnopqrst.supabase.co///',
        ),
        'https://abcdefghijklmnopqrst.supabase.co',
      );
    });

    test('removes API prefixes the SDK appends itself', () {
      for (final suffix in const [
        'rest/v1',
        'auth/v1',
        'storage/v1',
        'realtime/v1',
        'functions/v1',
        'graphql/v1',
      ]) {
        expect(
          SupabaseConfig.normalizeUrl(
            'https://abcdefghijklmnopqrst.supabase.co/$suffix',
          ),
          'https://abcdefghijklmnopqrst.supabase.co',
          reason: 'prefix /$suffix',
        );
        expect(
          SupabaseConfig.normalizeUrl(
            'https://abcdefghijklmnopqrst.supabase.co/$suffix/',
          ),
          'https://abcdefghijklmnopqrst.supabase.co',
          reason: 'prefix /$suffix/',
        );
      }
    });

    test('rewrites a dashboard address copied from the browser', () {
      // This is the exact regression: the dashboard host answers the login
      // POST with an empty 405, which the SDK reports as
      // "Received an empty response with status code 405".
      expect(
        SupabaseConfig.normalizeUrl(
          'https://supabase.com/dashboard/project/abcdefghijklmnopqrst',
        ),
        'https://abcdefghijklmnopqrst.supabase.co',
      );
      expect(
        SupabaseConfig.normalizeUrl(
          'https://supabase.com/dashboard/project/abcdefghijklmnopqrst/auth/v1/token?grant_type=password',
        ),
        'https://abcdefghijklmnopqrst.supabase.co',
      );
    });

    test('rewrites the legacy app.supabase.com project address', () {
      expect(
        SupabaseConfig.normalizeUrl(
          'https://app.supabase.com/project/abcdefghijklmnopqrst',
        ),
        'https://abcdefghijklmnopqrst.supabase.co',
      );
    });

    test('adds the https scheme when it is missing', () {
      expect(
        SupabaseConfig.normalizeUrl('abcdefghijklmnopqrst.supabase.co'),
        'https://abcdefghijklmnopqrst.supabase.co',
      );
    });

    test('upgrades http to https so requests are never redirected', () {
      expect(
        SupabaseConfig.normalizeUrl('http://abcdefghijklmnopqrst.supabase.co'),
        'https://abcdefghijklmnopqrst.supabase.co',
      );
    });

    test('drops a pasted query string or fragment', () {
      expect(
        SupabaseConfig.normalizeUrl(
          'https://abcdefghijklmnopqrst.supabase.co/?apikey=x#top',
        ),
        'https://abcdefghijklmnopqrst.supabase.co',
      );
    });

    test('keeps a custom domain and port', () {
      expect(
        SupabaseConfig.normalizeUrl('https://api.yuikal.app:8443/'),
        'https://api.yuikal.app:8443',
      );
    });

    test('rejects the Supabase website instead of a project URL', () {
      expect(
        () => SupabaseConfig.normalizeUrl('https://supabase.com/pricing'),
        throwsA(isA<SupabaseConfigException>()),
      );
      expect(
        () => SupabaseConfig.normalizeUrl('https://supabase.co'),
        throwsA(isA<SupabaseConfigException>()),
      );
      expect(
        () => SupabaseConfig.normalizeUrl('https://api.supabase.com'),
        throwsA(isA<SupabaseConfigException>()),
      );
    });

    test('rejects values that are not web addresses', () {
      expect(
        () => SupabaseConfig.normalizeUrl('not a url'),
        throwsA(isA<SupabaseConfigException>()),
      );
      expect(
        () => SupabaseConfig.normalizeUrl('ftp://example.com'),
        throwsA(isA<SupabaseConfigException>()),
      );
    });
  });

  group('SupabaseConfig key safety', () {
    test('accepts a publishable key', () {
      final config = SupabaseConfig.resolve(
        rawUrl: 'https://abcdefghijklmnopqrst.supabase.co',
        rawKey: 'sb_publishable_abc123',
      );
      expect(config!.key, 'sb_publishable_abc123');
    });

    test('accepts a legacy anon JWT', () {
      final anon = _jwt('anon');
      final config = SupabaseConfig.resolve(
        rawUrl: 'https://abcdefghijklmnopqrst.supabase.co',
        rawKey: anon,
      );
      expect(config!.key, anon);
    });

    test('rejects a secret key', () {
      expect(
        () => SupabaseConfig.resolve(
          rawUrl: 'https://abcdefghijklmnopqrst.supabase.co',
          rawKey: 'sb_secret_do_not_ship',
        ),
        throwsA(
          isA<SupabaseConfigException>().having(
            (e) => e.message,
            'message',
            contains('publishable'),
          ),
        ),
      );
    });

    test('rejects a legacy service_role JWT', () {
      expect(
        () => SupabaseConfig.resolve(
          rawUrl: 'https://abcdefghijklmnopqrst.supabase.co',
          rawKey: _jwt('service_role'),
        ),
        throwsA(isA<SupabaseConfigException>()),
      );
    });
  });
}
