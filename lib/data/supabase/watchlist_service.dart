import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/anime.dart';
import '../../models/watchlist_entry.dart';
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
  Future<List<WatchlistEntry>> fetch(String userId);

  /// Adding an anime that is already saved does nothing.
  Future<void> add(String userId, AnimeId id);

  Future<void> remove(String userId, AnimeId id);

  /// Updates the watch status for an existing saved anime belonging to [userId].
  Future<void> updateStatus(
    String userId,
    AnimeId id,
    WatchlistEntryStatus status,
  );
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

  /// Matches the `watchlist_status_allowed` database check constraint.
  static const _allowedStatuses = {
    'planning',
    'watching',
    'completed',
    'on_hold',
    'dropped',
  };

  SupabaseClient _client() {
    final client = _clientProvider();
    if (client == null) {
      throw const WatchlistException('Backend is not configured on this build.');
    }
    return client;
  }

  @override
  Future<List<WatchlistEntry>> fetch(String userId) async {
    final rows = await _client()
        .from(_table)
        .select('provider, provider_anime_id, status, created_at')
        .eq('user_id', userId)
        .order('created_at', ascending: false);

    final entries = <WatchlistEntry>[];
    for (final row in rows) {
      final entry = WatchlistEntry.tryFromMap(row);
      if (entry != null) entries.add(entry);
    }
    return entries;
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

  @override
  Future<void> updateStatus(
    String userId,
    AnimeId id,
    WatchlistEntryStatus status,
  ) async {
    if (!_allowedStatuses.contains(status.databaseValue)) {
      throw const WatchlistException('Invalid watchlist status.');
    }
    await _client()
        .from(_table)
        .update({'status': status.databaseValue})
        .eq('user_id', userId)
        .eq('provider', id.source.databaseValue)
        .eq('provider_anime_id', id.value);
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

  final _entries = <AnimeId, WatchlistEntry>{};
  final _pending = <AnimeId>{};
  String? _loadedFor;
  String? _syncingFor;
  int _generation = 0;
  WatchlistStatus _status = WatchlistStatus.idle;
  String? _error;

  WatchlistStatus get status => _status;

  /// Friendly message from the last failed load, or null.
  String? get errorMessage => _error;

  bool get isSignedIn => _userId() != null;

  bool isSaved(AnimeId id) => _entries.containsKey(id);

  /// Every saved anime for the signed-in user, in the order they were
  /// loaded in (newest first, same order [WatchlistStore.fetch] returns).
  List<AnimeId> get savedIds => List.unmodifiable(_entries.keys);

  /// Typed watchlist entries for the signed-in user, in the same order as
  /// [savedIds].
  List<WatchlistEntry> get entries => List.unmodifiable(_entries.values);

  /// Returns the cached entry for [id], or `null` if not saved.
  WatchlistEntry? entryFor(AnimeId id) => _entries[id];

  /// Returns the saved watch status for [id], or `null` if not saved.
  WatchlistEntryStatus? statusFor(AnimeId id) => _entries[id]?.status;

  /// True while a save, remove, or status update for [id] is still waiting
  /// for the server.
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
      _generation++;
      _entries.clear();
      _pending.clear();
      _loadedFor = null;
    }
    _syncingFor = userId;
    _status = WatchlistStatus.loading;
    _error = null;
    notifyListeners();

    try {
      final fetched = await _store.fetch(userId);
      // Signed out or switched accounts while loading: drop this result.
      if (_userId() != userId) return;
      _entries.clear();
      for (final entry in fetched) {
        _entries[entry.animeId] = entry;
      }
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
    _generation++;
    _entries.clear();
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

    final existing = _entries[id];
    final wasSaved = existing != null;
    final opGeneration = _generation;
    _pending.add(id);
    if (wasSaved) {
      _entries.remove(id);
    } else {
      _entries[id] = WatchlistEntry(
        provider: id.source,
        providerAnimeId: id.value,
      );
    }
    notifyListeners();
    try {
      await (wasSaved ? _remove(id) : _add(id));
    } catch (_) {
      if (_generation == opGeneration && _userId() == userId) {
        if (wasSaved) {
          _entries[id] = existing;
        } else {
          _entries.remove(id);
        }
      }
      rethrow;
    } finally {
      if (_generation == opGeneration) {
        _pending.remove(id);
        notifyListeners();
      }
    }
  }

  /// Updates the status for a saved anime [id] to [newStatus].
  ///
  /// The change shows immediately and rolls back if the server refuses it.
  /// Calls while another operation for the same anime is pending are ignored.
  /// Throws [WatchlistException] on failure or invalid preconditions.
  Future<void> updateStatus(
    AnimeId id,
    WatchlistEntryStatus newStatus,
  ) async {
    final userId = _requireUser();
    if (_status != WatchlistStatus.ready) {
      throw const WatchlistException(
        'Your watchlist is not ready yet. Try again in a moment.',
      );
    }
    if (!SupabaseWatchlistStore._allowedStatuses
        .contains(newStatus.databaseValue)) {
      throw const WatchlistException('Invalid watchlist status.');
    }
    if (_pending.contains(id)) return;

    final existing = _entries[id];
    if (existing == null) {
      throw const WatchlistException(
        'Add this anime to your watchlist before updating its status.',
      );
    }
    if (existing.status == newStatus) return;

    final opGeneration = _generation;
    _pending.add(id);
    _entries[id] = WatchlistEntry(
      provider: existing.provider,
      providerAnimeId: existing.providerAnimeId,
      status: newStatus,
      createdAt: existing.createdAt,
    );
    notifyListeners();

    try {
      await _persistStatus(id, newStatus);
    } catch (_) {
      if (_generation == opGeneration &&
          _userId() == userId &&
          _entries.containsKey(id)) {
        _entries[id] = existing;
      }
      rethrow;
    } finally {
      if (_generation == opGeneration) {
        _pending.remove(id);
        notifyListeners();
      }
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

  Future<void> _persistStatus(
    AnimeId id,
    WatchlistEntryStatus status,
  ) async {
    final userId = _requireUser();
    try {
      await _store.updateStatus(userId, id, status);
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
