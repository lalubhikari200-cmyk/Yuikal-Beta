import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:yuikal/data/anime_exception.dart';
import 'package:yuikal/data/anime_repository.dart';
import 'package:yuikal/models/anime.dart';

import '../fakes.dart';

void main() {
  const offline = AnimeException(AnimeErrorKind.network, 'offline');

  test('identical requests that are already running share one call', () async {
    final gate = Completer<List<Anime>>();
    final source = FakeSource((_) => gate.future);
    final repository = AnimeRepository([source]);

    final first = repository.trending();
    final second = repository.trending();
    gate.complete([anime(1, 'One')]);

    expect((await first).single.title, 'One');
    expect((await second).single.title, 'One');
    expect(source.calls, ['trending']);
  });

  test('a failure is shared by waiting callers but never remembered',
      () async {
    final gate = Completer<List<Anime>>();
    var failing = true;
    final source = FakeSource((_) => failing ? gate.future : [anime(1, 'Back')]);
    final repository = AnimeRepository([source]);

    final first = repository.ongoing();
    final second = repository.ongoing();
    final failures = Future.wait([
      expectLater(first, throwsA(isA<AnimeException>())),
      expectLater(second, throwsA(isA<AnimeException>())),
    ]);
    gate.completeError(offline);
    await failures;
    expect(source.calls, ['ongoing']);

    failing = false;
    expect((await repository.ongoing()).single.title, 'Back');
    expect(source.calls, ['ongoing', 'ongoing']);
  });

  test('older data stays visible when a refresh fails, and the next call retries',
      () async {
    var now = DateTime(2026, 1, 1);
    var working = true;
    final source = FakeSource((_) => working ? [anime(1, 'Saved')] : throw offline);
    final repository = AnimeRepository([source], clock: () => now);

    await repository.upcoming();
    working = false;
    now = now.add(const Duration(minutes: 10)); // older than fresh, still usable
    expect((await repository.upcoming()).single.title, 'Saved');
    expect((await repository.upcoming()).single.title, 'Saved');
    expect(source.calls, hasLength(3)); // each call after expiry asks again
  });

  test('an unexpected exception becomes a friendly AnimeException', () async {
    final repository = AnimeRepository([
      FakeSource((_) => throw StateError('secret detail')),
    ]);

    await expectLater(
      repository.trending(),
      throwsA(
        isA<AnimeException>().having(
          (e) => e.message,
          'message',
          'Something went wrong while loading.',
        ),
      ),
    );
  });

  test('an empty Home list is not remembered, so the next call asks again',
      () async {
    var answers = <Anime>[];
    final source = FakeSource((_) => answers);
    final repository = AnimeRepository([source]);

    expect(await repository.recentlyAired(), isEmpty);
    answers = [anime(1, 'Now Here')];
    expect((await repository.recentlyAired()).single.title, 'Now Here');
    expect(source.calls, ['recentlyAired', 'recentlyAired']);
  });

  test('an empty refresh keeps older Home data instead of blanking it',
      () async {
    var now = DateTime(2026, 1, 1);
    var answers = [anime(1, 'Saved')];
    final source = FakeSource((_) => answers);
    final repository = AnimeRepository([source], clock: () => now);

    await repository.trending();
    answers = [];
    now = now.add(const Duration(minutes: 10));
    expect((await repository.trending()).single.title, 'Saved');
  });

  test('an empty search result is still a real answer and is cached', () async {
    final source = FakeSource((_) => <Anime>[]);
    final repository = AnimeRepository([source]);

    expect(await repository.search('zzzz'), isEmpty);
    expect(await repository.search('zzzz'), isEmpty);
    expect(source.calls, ['search:zzzz']);
  });

  test('missing movie support is a failed Future, not a throw', () async {
    final repository = AnimeRepository([FakeSource((_) => [])]);

    await expectLater(repository.movies(), throwsA(isA<AnimeException>()));
  });

  test('an empty Home list from one source does not stop the next source',
      () async {
    final first = FakeSource((_) => <Anime>[]);
    final second = FakeSource((_) => [anime(2, 'From Backup')]);
    final repository = AnimeRepository([first, second]);

    expect((await repository.trending()).single.title, 'From Backup');
    expect(first.calls, ['trending']);
    expect(second.calls, ['trending']);

    // The good answer is cached as fresh, so no source is asked again.
    await repository.trending();
    expect(first.calls, hasLength(1));
    expect(second.calls, hasLength(1));
  });

  test('when every source is empty the result is empty but not remembered',
      () async {
    final first = FakeSource((_) => <Anime>[]);
    final second = FakeSource((_) => <Anime>[]);
    final repository = AnimeRepository([first, second]);

    expect(await repository.ongoing(), isEmpty);
    expect(await repository.ongoing(), isEmpty);
    expect(first.calls, hasLength(2));
    expect(second.calls, hasLength(2));
  });

  test('older data wins when one source fails and the other is empty',
      () async {
    var now = DateTime(2026, 1, 1);
    var working = true;
    final first = FakeSource((_) => working ? [anime(1, 'Saved')] : throw offline);
    final second = FakeSource((_) => <Anime>[]);
    final repository = AnimeRepository([first, second], clock: () => now);

    await repository.upcoming();
    working = false;
    now = now.add(const Duration(minutes: 10));
    expect((await repository.upcoming()).single.title, 'Saved');
  });

  test('empty because of one failure and one empty answer is empty, not an error',
      () async {
    final repository = AnimeRepository([
      FakeSource((_) => throw offline),
      FakeSource((_) => <Anime>[]),
    ]);

    expect(await repository.recentlyAired(), isEmpty);
  });
}
