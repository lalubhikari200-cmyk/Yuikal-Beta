import 'dart:convert';

/// A build-time Supabase configuration problem the developer can fix.
///
/// Messages never contain the configured URL or key, so they are safe to log.
class SupabaseConfigException implements Exception {
  const SupabaseConfigException(this.message);

  final String message;

  @override
  String toString() => 'SupabaseConfigException: $message';
}

/// Supabase connection details compiled into the app.
///
/// `SUPABASE_URL` must be the **project** URL from the dashboard's Connect
/// dialog (`https://<project-ref>.supabase.co`). A frequent mistake is pasting
/// the dashboard address from the browser instead. That host answers the
/// login `POST` with an empty HTTP 405, which the Supabase SDK reports as
/// "Received an empty response with status code 405".
///
/// [resolve] accepts the URLs people actually paste and turns them into the
/// project base URL the SDK expects. The SDK appends `/auth/v1`, `/rest/v1`
/// and the other service prefixes itself.
class SupabaseConfig {
  const SupabaseConfig({required this.url, required this.key});

  /// Build-time define names read by `main.dart`.
  static const urlDefine = 'SUPABASE_URL';
  static const keyDefine = 'SUPABASE_KEY';

  /// Accepted alias for [keyDefine]; `.env.example` used this name.
  static const publishableKeyDefine = 'SUPABASE_PUBLISHABLE_KEY';

  /// The normalised project URL, for example `https://abc.supabase.co`.
  final String url;

  /// The publishable (or legacy anon) key. Never a secret/service_role key.
  final String key;

  /// Returns null when the build has no credentials (unit tests, a plain
  /// `flutter run`). Throws [SupabaseConfigException] when values are present
  /// but cannot be used.
  static SupabaseConfig? resolve({
    required String rawUrl,
    required String rawKey,
  }) {
    final url = rawUrl.trim();
    final key = rawKey.trim();
    if (url.isEmpty || key.isEmpty) return null;
    return SupabaseConfig(url: normalizeUrl(url), key: _validateKey(key));
  }

  /// Path prefixes the Supabase SDK adds to the base URL.
  static const _apiPathSuffixes = <String>[
    '/rest/v1',
    '/auth/v1',
    '/storage/v1',
    '/realtime/v1',
    '/functions/v1',
    '/graphql/v1',
  ];

  /// `https://supabase.com/dashboard/project/<ref>` and the legacy
  /// `https://app.supabase.com/project/<ref>`.
  static final _dashboardPath = RegExp(
    r'^(?:www\.|app\.)?supabase\.com/(?:dashboard/)?project/([a-z0-9]{16,32})(?:[/?#].*)?$',
    caseSensitive: false,
  );

  /// Turns a pasted URL into the canonical `https://<host>` project base URL.
  static String normalizeUrl(String raw) {
    var value = raw.trim();
    if (value.isEmpty) {
      throw const SupabaseConfigException('SUPABASE_URL is empty.');
    }

    // A dashboard address copied from the browser is rewritten to the real
    // project URL instead of failing every API call with an opaque 405.
    if (!value.contains('://')) value = 'https://$value';
    final Uri parsed;
    try {
      parsed = Uri.parse(value);
    } on FormatException {
      throw const SupabaseConfigException(
        'SUPABASE_URL is not a valid web address.',
      );
    }
    final dashboardMatch = _dashboardPath.firstMatch(
      '${parsed.host}${parsed.path}',
    );
    if (dashboardMatch != null) {
      return 'https://${dashboardMatch.group(1)!.toLowerCase()}.supabase.co';
    }

    if (parsed.scheme.toLowerCase() == 'http') {
      value = parsed.replace(scheme: 'https').toString();
    }
    final uri = Uri.parse(value);
    final host = uri.host.toLowerCase();
    final validHost = RegExp(
      r'^[a-z0-9](?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]*[a-z0-9])?)*$',
    );
    if (host.isEmpty || !validHost.hasMatch(host)) {
      throw const SupabaseConfigException(
        'SUPABASE_URL is not a valid web address.',
      );
    }
    if (uri.scheme.toLowerCase() != 'https') {
      throw const SupabaseConfigException(
        'SUPABASE_URL must start with https:// (the Supabase project URL).',
      );
    }
    if (host == 'supabase.co' ||
        host == 'supabase.com' ||
        host.endsWith('.supabase.com')) {
      throw const SupabaseConfigException(
        'SUPABASE_URL points at the Supabase website, not a project. Use the '
        'project URL from the dashboard Connect dialog: '
        'https://<project-ref>.supabase.co',
      );
    }

    var path = uri.path;
    while (path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }
    var stripped = true;
    while (stripped) {
      stripped = false;
      final lower = path.toLowerCase();
      for (final suffix in _apiPathSuffixes) {
        if (lower.endsWith(suffix)) {
          path = path.substring(0, path.length - suffix.length);
          stripped = true;
          break;
        }
      }
      while (path.endsWith('/')) {
        path = path.substring(0, path.length - 1);
      }
    }

    // Build a fresh URI: Uri.replace keeps the old query/fragment when the
    // replacement is null and emits a bare "?#" when it is empty, so neither
    // form can remove a pasted query string.
    final normalized = Uri(
      scheme: 'https',
      host: host,
      port: uri.hasPort ? uri.port : null,
      path: path,
    );
    return normalized.toString();
  }

  /// Rejects keys that must never ship inside an app, and trims the value.
  static String _validateKey(String raw) {
    final key = raw.trim();
    if (key.startsWith('sb_secret_')) {
      throw const SupabaseConfigException(
        'SUPABASE_KEY is a secret key. Use the publishable key '
        '(sb_publishable_...); a secret key must never be shipped in the app.',
      );
    }
    if (key.startsWith('eyJ') && _jwtRole(key) == 'service_role') {
      throw const SupabaseConfigException(
        'SUPABASE_KEY is a service_role key. Use the publishable key '
        '(sb_publishable_...) instead.',
      );
    }
    return key;
  }

  /// Reads the `role` claim of a legacy Supabase JWT, or null when it is not
  /// a readable JWT. Only used to refuse a service_role key.
  static String? _jwtRole(String token) {
    final parts = token.split('.');
    if (parts.length != 3) return null;
    try {
      var payload = parts[1].replaceAll('-', '+').replaceAll('_', '/');
      payload = payload.padRight(
        payload.length + (4 - payload.length % 4) % 4,
        '=',
      );
      final data = jsonDecode(utf8.decode(base64Decode(payload)));
      final role = data is Map ? data['role'] : null;
      return role is String ? role : null;
    } catch (_) {
      return null;
    }
  }
}
