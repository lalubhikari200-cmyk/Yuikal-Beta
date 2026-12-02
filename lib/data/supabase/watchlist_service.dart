import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/anime.dart';
import 'supabase_client.dart';

/// Shown when a signed-out user tries to use the wishlist.
const watchlistSignInHint =
    'Sign in from the Profile tab to save anime to your watchlist.';

/// A problem the user can read. Safe to show in a SnackBar.
class WatchlistException implements Exception {
  const WatchlistException(this.message);

  final String message;

  @override
  String toString() => 'WatchlistException: $message';
}

/// Raw access to the `watchlist_entries` table.
///
/// Only [SupabaseWatchlistStore] knows table and column names. Screens use
/// [WatchlistService], which adds the signed-in check and friendly errors.
abstract interface class WatchlistStore {
  Future<List<AnimeId>> fetch(String userId);

  /// Adding an anime that is already saved does nothing.
  Future<void> add(String userId, AnimeId id);

  Future<void> remove(String userId, AnimeId id);
}

/// Talks to Supabase. Row Level Security also limits every call to the
/// signed-in user's own rows; the explicit `user_id` filters are a second layer.
class SupabaseWatchlistStore implements WatchlistStore {
  SupabaseWatchlistStore({SupabaseClient? Function()? clientProvider})
      : _clientProvider = clientProvider ?? _defaultClientProvider;

  final SupabaseClient? Function() _clientProvider;

  static SupabaseClient? _defaultClientProvider() => supabaseClient;

  static const _table = 'watchlist_entries';

  /// Must match the unique constraint `watchlist_unique_anime`.
  static const _conflictColumns = 'user_id,provider,provider_anime_id';

  SupabaseClient _client() {
    final client = _clientProvider();
    if (client == null) {
      throw const WatchlistException('Backend is not configured on this build.');
    }
    return client;
  }

  @override
  Future<List<AnimeId>> fetch(String userId) async {
    final rows = await _client()
        .from(_table)
        .select('provider, provider_anime_id')
        .eq('user_id', userId)
        .order('created_at', ascending: false);

    final ids = <AnimeId>[];
    for (final row in rows) {
      final id = _toAnimeId(row);
      if (id != null) ids.add(id);
    }
    return ids;
  }

  @override
  Future<void> add(String userId, AnimeId id) async {
    await _client().from(_table).upsert(
      {
        'user_id': userId,
        'provider': id.source.databaseValue,
        'provider_anime_id': id.value,
      },
      onConflict: _conflictColumns,
      ignoreDuplicates: true,
    );
  }

  @override
  Future<void> remove(String userId, AnimeId id) async {
    await _client()
        .from(_table)
        .delete()
        .eq('user_id', userId)
        .eq('provider', id.source.databaseValue)
        .eq('provider_anime_id', id.value);
  }

  /// Rows from providers this app does not know are skipped.
  static AnimeId? _toAnimeId(Map<String, dynamic> row) {
    final provider = row['provider'];
    final value = row['provider_anime_id'];
    if (value is! int) return null;
    for (final source in AnimeIdSource.values) {
      if (source.databaseValue == provider) return AnimeId(source, value);
    }
    return null;
  }
}

/// Where the wishlist loading is in its life cycle.
enum WatchlistStatus { idle, loading, ready, error }

/// Watchlist operations and the in-memory list for the signed-in user.
/// Screens listen to it, so Home and Details always show the same state.
class WatchlistService extends ChangeNotifier {
  WatchlistService({
    required this._store,
    required this._userId,
  });

  final WatchlistStore _store;
  final String? Function() _userId;

  final _saved = <AnimeId>{};
  final _pending = <AnimeId>{};
  String? _loadedFor;
  String? _syncingFor;
  WatchlistStatus _status = WatchlistStatus.idle;
  String? _error;

  WatchlistStatus get status => _status;

  /// Friendly message from the last failed load, or null.
  String? get errorMessage => _error;

  bool get isSignedIn => _userId() != null;

  bool isSaved(AnimeId id) => _saved.contains(id);

  /// Every saved anime for the signed-in user, in the order they were
  /// loaded in (newest first, same order [WatchlistStore.fetch] returns).
  List<AnimeId> get savedIds => List.unmodifiable(_saved);

  /// True while a save or remove for [id] is still waiting for the server.
  bool isPending(AnimeId id) => _pending.contains(id);

  /// Loads the signed-in user's wishlist into memory.
  /// Does nothing if this account is already loaded or loading, unless
  /// [force] is true. When signed out, clears the in-memory list instead.
  Future<void> sync({bool force = false}) async {
    final userId = _userId();
    if (userId == null) {
      clear();
      return;
    }
    if (!force && (_syncingFor == userId || _loadedFor == userId)) return;
    if (_loadedFor != userId) {
      // Never show the previous account's list while this one loads.
      _saved.clear();
      _pending.clear();
      _loadedFor = null;
    }
    _syncingFor = userId;
    _status = WatchlistStatus.loading;
    _error = null;
    notifyListeners();

    try {
      final ids = await _store.fetch(userId);
      // Signed out or switched accounts while loading: drop this result.
      if (_userId() != userId) return;
      _saved
        ..clear()
        ..addAll(ids);
      _loadedFor = userId;
      _status = WatchlistStatus.ready;
    } catch (_) {
      if (_userId() != userId) return;
      _status = WatchlistStatus.error;
      _error = 'Could not load your watchlist. Check your connection and try again.';
    } finally {
      if (_syncingFor == userId) _syncingFor = null;
      notifyListeners();
    }
  }

  /// Forgets the in-memory list. Call on sign-out.
  void clear() {
    _saved.clear();
    _pending.clear();
    _loadedFor = null;
    _syncingFor = null;
    _status = WatchlistStatus.idle;
    _error = null;
    notifyListeners();
  }

  /// Saves [id] if it is not saved yet, or removes it if it is. The change
  /// shows at once and is rolled back if the server refuses it. Taps while
  /// a request for the same anime is pending are ignored.
  /// Throws [WatchlistException] on failure.
  Future<void> toggle(AnimeId id) async {
    final userId = _requireUser();
    if (_status != WatchlistStatus.ready) {
      // Without the loaded list we cannot tell whether [id] is already saved.
      throw const WatchlistException(
        'Your watchlist is not ready yet. Try again in a moment.',
      );
    }
    if (_pending.contains(id)) return;

    final wasSaved = _saved.contains(id);
    _pending.add(id);
    _setSaved(id, !wasSaved);
    notifyListeners();
    try {
      await (wasSaved ? _remove(id) : _add(id));
    } catch (_) {
      if (_userId() == userId) _setSaved(id, wasSaved);
      rethrow;
    } finally {
      _pending.remove(id);
      notifyListeners();
    }
  }

  void _setSaved(AnimeId id, bool saved) {
    if (saved) {
      _saved.add(id);
    } else {
      _saved.remove(id);
    }
  }

  String _requireUser() {
    final id = _userId();
    if (id == null) {
      throw const WatchlistException('Sign in to save anime to your watchlist.');
    }
    return id;
  }

  Future<void> _add(AnimeId id) async {
    final userId = _requireUser();
    try {
      await _store.add(userId, id);
    } catch (error) {
      throw _friendly(error);
    }
  }

  Future<void> _remove(AnimeId id) async {
    final userId = _requireUser();
    try {
      await _store.remove(userId, id);
    } catch (error) {
      throw _friendly(error);
    }
  }

  /// Never shows raw server or network text to the user.
  static WatchlistException _friendly(Object error) {
    if (error is WatchlistException) return error;
    return const WatchlistException(
      'Could not update your watchlist. Check your connection and try again.',
    );
  }
}

/// The app-wide watchlist, backed by Supabase.
final watchlistService = WatchlistService(
  store: SupabaseWatchlistStore(),
  userId: () => supabaseClient?.auth.currentUser?.id,
);
