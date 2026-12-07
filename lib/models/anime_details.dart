import 'anime.dart';

/// Full information for one anime, from the single-anime endpoint.
///
/// Every field except [id] and [title] can be missing, so the screen must
/// hide empty values rather than show placeholders.
class AnimeDetails {
  const AnimeDetails({
    required this.id,
    required this.title,
    this.titleJapanese,
    this.alternativeTitles = const [],
    this.imageUrl,
    this.synopsis,
    this.background,
    this.type,
    this.status,
    this.episodes,
    this.score,
    this.scoredBy,
    this.rank,
    this.popularity,
    this.members,
    this.ageRating,
    this.source,
    this.duration,
    this.aired,
    this.season,
    this.year,
    this.broadcast,
    this.genres = const [],
    this.themes = const [],
    this.studios = const [],
    this.trailer, // NEW: YouTube trailer info from Tenrai API
    this.streaming, // NEW: Streaming provider links from Tenrai API
  });

  final AnimeId id;
  final String title;
  final String? titleJapanese;

  /// English and other spellings, without duplicates of [title].
  final List<String> alternativeTitles;
  final String? imageUrl;
  final String? synopsis;

  /// Extra background text the API sometimes provides.
  final String? background;

  /// For example "TV", "Movie".
  final String? type;

  /// For example "Finished Airing", "Currently Airing".
  final String? status;

  /// Null when the number of episodes is not known yet.
  final int? episodes;

  /// Always on a 0-10 scale.
  final double? score;
  final int? scoredBy;
  final int? rank;
  final int? popularity;
  final int? members;

  /// For example "PG-13 - Teens 13 or older".
  final String? ageRating;

  /// For example "Manga", "Original".
  final String? source;

  /// For example "24 min per ep".
  final String? duration;

  /// Human-readable airing range, for example "Apr 3, 1998 to Apr 24, 1999".
  final String? aired;

  /// "winter", "spring", "summer" or "fall".
  final String? season;
  final int? year;

  /// For example "Saturdays at 01:00 (JST)".
  final String? broadcast;

  final List<String> genres;
  final List<String> themes;
  final List<String> studios;

  /// YouTube trailer information from the Tenrai API.
  /// Can contain a youtubeId, url, embedUrl, title, views, etc.
  final AnimeTrailer? trailer;

/// Streaming provider links from the Tenrai API.
  /// Each link has a provider name and a streaming URL.
  final List<ExternalLink>? streaming;
}

/// YouTube trailer information returned by the Tenrai API.
class AnimeTrailer {
  const AnimeTrailer({
    this.youtubeId,
    this.url,
    this.embedUrl,
    this.title,
    this.views,
    this.likes,
    this.dislikes,
    this.commentCount,
    this.publishedAt,
    this.duration,
    this.privacyStatus,
    this.regionRestriction,
    this.embeddable,
  });

  /// YouTube video ID (11 characters).
  final String? youtubeId;

  /// Full YouTube URL.
  final String? url;

  /// Embed URL for iframe embedding.
  final String? embedUrl;

  /// Video title.
  final String? title;

  /// Number of views.
  final int? views;

  /// Number of likes.
  final int? likes;

  /// Number of dislikes.
  final int? dislikes;

  /// Number of comments.
  final int? commentCount;

  /// When the video was published on YouTube.
  final DateTime? publishedAt;

  /// Video duration (e.g. "PT4M13S").
  final String? duration;

  /// e.g. "public", "unlisted", "private".
  final String? privacyStatus;

  /// Countries where YouTube allows or blocks the video.
  final RegionRestriction? regionRestriction;

  /// Whether the video can be embedded.
  final bool? embeddable;

  /// Create an [AnimeTrailer] from a Map (JSON) returned by the Tenrai API.
  /// Missing or malformed fields are silently treated as null/missing — this
  /// method must never throw, or it will prevent the rest of the Anime Details
  /// from loading (intermittent user-visible errors).
  factory AnimeTrailer.fromMap(Map<String, dynamic> map) {
    final m = map;

    String? youtubeId(m) => m['youtube_id'] is String ? m['youtube_id'] : null;
    String? url(m) => m['url'] is String ? m['url'] : null;
    String? embedUrl(m) => m['embed_url'] is String ? m['embed_url'] : null;
    String? title(m) => m['title'] is String ? m['title'] : null;

    return AnimeTrailer(
      youtubeId: youtubeId(m),
      url: url(m),
      embedUrl: embedUrl(m),
      title: title(m),
      views: AnimeTrailer._int(m['views']),
      likes: AnimeTrailer._int(m['likes']),
      dislikes: AnimeTrailer._int(m['dislikes']),
      commentCount: AnimeTrailer._int(m['comment_count']),
      // published_at may be a non-standard string or missing entirely
      publishedAt: _parseDateTime(m['published_at']),
      duration: m['duration'] is String ? m['duration'] : null,
      privacyStatus: m['privacy_status'] is String ? m['privacy_status'] : null,
      regionRestriction: _regionRestriction(m['region_restriction']),
      embeddable: _bool(m['embeddable']),
    );
  }

  static DateTime? _parseDateTime(dynamic value) {
    if (value is! String) return null;
    try { return DateTime.parse(value); } catch (_) { return null; }
  }

  static RegionRestriction? _regionRestriction(dynamic value) {
    if (value is! Map<String, dynamic>) return null;
    final allowed = _listOfStrings(value['allowed']);
    final blocked = _listOfStrings(value['blocked']);
    if (allowed.isEmpty && blocked.isEmpty) return null;
    return RegionRestriction(allowed: allowed, blocked: blocked);
  }

  static List<String> _listOfStrings(dynamic value) {
    if (value is! List) return <String>[];
    final result = <String>[];
    for (final item in value) {
      if (item is String) result.add(item);
    }
    return result;
  }

  static bool? _bool(dynamic value) => value is bool ? value : null;


  static int? _int(dynamic value) => value is int ? value : null;
}

/// A streaming provider link from the Tenrai API.
/// Contains the provider name and a streaming URL.
class ExternalLink {
  const ExternalLink({
    required this.name,
    required this.url,
  });

  /// Provider name (e.g. "Crunchyroll", "Netflix", "HIDIVE").
  final String? name;

  /// Streaming URL for the provider.
  final String? url;

  factory ExternalLink.fromMap(Map<String, dynamic> map) {
    final name = map['name'];
    return ExternalLink(
      name: name is String && name.trim().isNotEmpty ? name : null,
      url: _url(map['url']),
    );
  }

  static String? _url(Object? value) =>
      value is String && value.isNotEmpty && _isValidUrl(value) ? value : null;

  static bool _isValidUrl(dynamic url) {
    if (url == null) return false;
    return url.startsWith('http://') || url.startsWith('https://');
  }
}

/// Region restriction for YouTube videos.
class RegionRestriction {
  const RegionRestriction({
    this.allowed,
    this.blocked,
  });

  /// Two-letter country codes where the video is allowed.
  final List<String>? allowed;

  /// Two-letter country codes where the video is blocked.
  final List<String>? blocked;
}