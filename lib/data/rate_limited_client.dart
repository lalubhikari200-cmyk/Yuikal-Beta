import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'anime_exception.dart';

/// GET requests with rate limiting, timeout, one retry after "429" and
/// readable errors. Any data source can use it with its own limits.
class RateLimitedClient {
  RateLimitedClient({
    http.Client? client,
    required this.minSpacing,
    required this.maxPerMinute,
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final Duration minSpacing;
  final int maxPerMinute;

  final _sentAt = Queue<DateTime>();
  Future<void> _queue = Future.value();

  Future<Object?> getJson(Uri uri) async {
    final response = await _send(uri);
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const AnimeException(
        AnimeErrorKind.badData,
        'The server sent an unreadable reply.',
      );
    }
  }

  Future<http.Response> _send(Uri uri, {bool retried = false}) async {
    await _waitForTurn();

    final http.Response response;
    try {
      response = await _client.get(uri, headers: {
        'Accept': 'application/json',
      }).timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const AnimeException(
        AnimeErrorKind.timeout,
        'The server took too long to reply.',
      );
    } on Exception {
      throw const AnimeException(
        AnimeErrorKind.network,
        'Could not connect. Check your internet.',
      );
    }

    if (response.statusCode == 200) return response;

    if (response.statusCode == 429) {
      if (!retried) {
        final seconds = int.tryParse(response.headers['retry-after'] ?? '') ?? 2;
        if (seconds > 0) {
          await Future<void>.delayed(Duration(seconds: seconds.clamp(1, 15)));
        }
        return _send(uri, retried: true);
      }
      throw const AnimeException(
        AnimeErrorKind.rateLimited,
        'Too many requests. Please wait a minute.',
      );
    }

    throw AnimeException(
      AnimeErrorKind.server,
      'Server error (${response.statusCode}). Please try again.',
    );
  }

  /// Lets requests start one at a time, within the rate limits.
  Future<void> _waitForTurn() {
    return _queue = _queue.then((_) async {
      final now = DateTime.now();
      const minute = Duration(minutes: 1);
      while (_sentAt.isNotEmpty && now.difference(_sentAt.first) >= minute) {
        _sentAt.removeFirst();
      }

      var wait = Duration.zero;
      if (_sentAt.isNotEmpty) {
        final spacing = minSpacing - now.difference(_sentAt.last);
        if (spacing > wait) wait = spacing;
      }
      if (_sentAt.length >= maxPerMinute) {
        final window = minute - now.difference(_sentAt.first);
        if (window > wait) wait = window;
      }
      if (wait > Duration.zero) await Future<void>.delayed(wait);
      _sentAt.add(DateTime.now());
    });
  }
}
