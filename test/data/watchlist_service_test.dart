import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:yuikal/data/anime_exception.dart';
import 'package:yuikal/data/supabase/watchlist_service.dart';
import 'package:yuikal/models/anime.dart';

import '../fakes.dart';

const _a = AnimeId(AnimeIdSource.myAnimeList, 1);
const _b = AnimeId(AnimeIdSource.myAnimeList, 2);

WatchlistService _service(FakeWatchlistStore store, FakeSession session) =>
    WatchlistService(store: store, userId: () => session.id);

void main() {
  group('WatchlistService.sync', () {
    test('loads only the signed-in user rows', () async {
      final store = FakeWatchlistStore()
        ..rows['user-1'] = {_a}
        ..rows['user-2'] = {_b};
      final session = FakeSession()..id = 'user-1';
      final service = _service(store, session);

      await service.sync();

      expect(service.status, WatchlistStatus.ready);
      expect(service.isSaved(_a), isTrue);
      expect(service.isSaved(_b), isFalse);
    });

    test('is idempotent: a second call does not refetch', () async {
      final store = FakeWatchlistStore();
      final session = FakeSession()..id = 'user-1';
      final service = _service(store, session);

      await service.sync();
      await service.sync();

      expect(store.fetchCalls, 1);
    });

    test('force reloads even when already loaded', () async {
      final store = FakeWatchlistStore();
      final session = FakeSession()..id = 'user-1';
      final service = _service(store, session);

      await service.sync();
      await service.sync(force: true);

      expect(store.fetchCalls, 2);
    });

    test('a failed load shows a friendly message, never raw error text', () async {
      final store = FakeWatchlistStore()
        ..fetchError = Exception('SocketException: raw server detail');
      final session = FakeSession()..id = 'user-1';
      final service = _service(store, session);

      await service.sync();

      expect(service.status, WatchlistStatus.error);
      expect(service.errorMessage, contains('Could not load your watchlist'));
      expect(service.errorMessage, isNot(contains('SocketException')));
    });

    test('a retry after an error loads the list', () async {
      final store = FakeWatchlistStore()..fetchError = Exception('offline');
      final session = FakeSession()..id = 'user-1';
      final service = _service(store, session);

      await service.sync();
      expect(service.status, WatchlistStatus.error);

      store
        ..fetchError = null
        ..rows['user-1'] = {_a};
      await service.sync(force: true);

      expect(service.status, WatchlistStatus.ready);
      expect(service.isSaved(_a), isTrue);
    });

    test('signed-out sync clears the list and does not call the store', () async {
      final store = FakeWatchlistStore()..rows['user-1'] = {_a};
      final session = FakeSession()..id = 'user-1';
      final service = _service(store, session);
      await service.sync();

      session.id = null;
      await service.sync();

      expect(service.status, WatchlistStatus.idle);
      expect(service.isSaved(_a), isFalse);
      expect(store.fetchCalls, 1);
    });

    test('account switch never shows the previous account list', () async {
      final store = FakeWatchlistStore()
        ..rows['user-1'] = {_a}
        ..rows['user-2'] = {_b};
      final session = FakeSession()..id = 'user-1';
      final service = _service(store, session);
      await service.sync();
      expect(service.isSaved(_a), isTrue);

      final gate = Completer<void>();
      store.fetchGate = gate;
      session.id = 'user-2';
      final pending = service.sync();

      // While user-2 is loading, user-1's anime must not be visible.
      expect(service.isSaved(_a), isFalse);
      expect(service.status, WatchlistStatus.loading);

      gate.complete();
      await pending;
      expect(service.isSaved(_b), isTrue);
      expect(service.isSaved(_a), isFalse);
    });

    test('a slow result for the old account is dropped after a switch', () async {
      final store = FakeWatchlistStore()
        ..rows['user-1'] = {_a}
        ..rows['user-2'] = {_b};
      final session = FakeSession()..id = 'user-1';
      final service = _service(store, session);

      final gate = Completer<void>();
      store.fetchGate = gate;
      final oldLoad = service.sync();

      session.id = 'user-2';
      store.fetchGate = null;
      await service.sync(force: true);

      gate.complete();
      await oldLoad;

      expect(service.isSaved(_b), isTrue);
      expect(service.isSaved(_a), isFalse);
    });
  });

  group('WatchlistService.toggle', () {
    test('saving adds the anime and it persists in the store', () async {
      final store = FakeWatchlistStore();
      final session = FakeSession()..id = 'user-1';
      final service = _service(store, session);
      await service.sync();

      await service.toggle(_a);

      expect(service.isSaved(_a), isTrue);
      expect(store.rows['user-1'], contains(_a));
      expect(store.addCalls, 1);
    });

    test('toggling a saved anime removes it', () async {
      final store = FakeWatchlistStore()..rows['user-1'] = {_a};
      final session = FakeSession()..id = 'user-1';
      final service = _service(store, session);
      await service.sync();

      await service.toggle(_a);

      expect(service.isSaved(_a), isFalse);
      expect(store.rows['user-1'], isNot(contains(_a)));
      expect(store.removeCalls, 1);
    });

    test('duplicate tap while pending sends only one write', () async {
      final store = FakeWatchlistStore();
      final session = FakeSession()..id = 'user-1';
      final service = _service(store, session);
      await service.sync();

      final gate = Completer<void>();
      store.writeGate = gate;
      final first = service.toggle(_a);
      expect(service.isPending(_a), isTrue);

      await service.toggle(_a); // ignored while pending
      gate.complete();
      await first;

      expect(store.addCalls, 1);
      expect(service.isPending(_a), isFalse);
    });

    test('a failed save rolls the optimistic change back and throws', () async {
      final store = FakeWatchlistStore()
        ..writeError = Exception('network down');
      final session = FakeSession()..id = 'user-1';
      final service = _service(store, session);
      await service.sync();

      await expectLater(
        service.toggle(_a),
        throwsA(isA<WatchlistException>()),
      );

      expect(service.isSaved(_a), isFalse);
      expect(service.isPending(_a), isFalse);
    });

    test('a failed remove rolls back to saved', () async {
      final store = FakeWatchlistStore()..rows['user-1'] = {_a};
      final session = FakeSession()..id = 'user-1';
      final service = _service(store, session);
      await service.sync();
      store.writeError = Exception('network down');

      await expectLater(
        service.toggle(_a),
        throwsA(isA<WatchlistException>()),
      );

      expect(service.isSaved(_a), isTrue);
    });

    test('signed-out toggle throws a sign-in message and writes nothing', () async {
      final store = FakeWatchlistStore();
      final session = FakeSession();
      final service = _service(store, session);

      await expectLater(
        service.toggle(_a),
        throwsA(
          isA<WatchlistException>().having(
            (e) => e.message,
            'message',
            contains('Sign in'),
          ),
        ),
      );
      expect(store.addCalls, 0);
    });

    test('toggle before the list is ready is refused, not guessed', () async {
      final store = FakeWatchlistStore();
      final session = FakeSession()..id = 'user-1';
      final service = _service(store, session);

      await expectLater(
        service.toggle(_a),
        throwsA(isA<WatchlistException>()),
      );
      expect(store.addCalls, 0);
    });
  });

  group('WatchlistService.clear', () {
    test('logout clears the in-memory list and status', () async {
      final store = FakeWatchlistStore()..rows['user-1'] = {_a};
      final session = FakeSession()..id = 'user-1';
      final service = _service(store, session);
      await service.sync();

      service.clear();

      expect(service.isSaved(_a), isFalse);
      expect(service.status, WatchlistStatus.idle);
    });

    test('login after logout reloads only the new account', () async {
      final store = FakeWatchlistStore()
        ..rows['user-1'] = {_a}
        ..rows['user-2'] = {_b};
      final session = FakeSession()..id = 'user-1';
      final service = _service(store, session);
      await service.sync();

      service.clear();
      session.id = null;
      session.id = 'user-2';
      await service.sync(force: true);

      expect(service.isSaved(_b), isTrue);
      expect(service.isSaved(_a), isFalse);
    });

    test('notifies listeners on clear and on sync', () async {
      final store = FakeWatchlistStore();
      final session = FakeSession()..id = 'user-1';
      final service = _service(store, session);
      var notifications = 0;
      service.addListener(() => notifications++);

      await service.sync();
      final afterSync = notifications;
      service.clear();

      expect(afterSync, greaterThan(0));
      expect(notifications, greaterThan(afterSync));
    });
  });
}
