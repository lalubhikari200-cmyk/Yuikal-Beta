enum AnimeErrorKind { network, timeout, rateLimited, server, badData, unsupported }

/// The only error type the screens need to know about.
class AnimeException implements Exception {
  const AnimeException(this.kind, this.message);

  final AnimeErrorKind kind;

  /// Safe to show to the user.
  final String message;

  @override
  String toString() => 'AnimeException(${kind.name}): $message';
}
