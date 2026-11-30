import 'package:flutter_test/flutter_test.dart';
import 'package:yuikal/data/anime_data_source.dart';
import 'package:yuikal/data/anime_exception.dart';
import 'package:yuikal/data/anime_repository.dart';

import '../fakes.dart';

void main() {
  const offline = AnimeException(AnimeErrorKind.network, 'offline');

  test('uses the backup source when the first one fails', () async {
    final repository = AnimeRepository([
      FakeSource((_) => throw offline),
      FakeSource((_) => [anime(2, 'Backup')]),
    ]);
    expect((await repository.trending()).single.title, 'Backup');
  });

  test('a crashing source does not stop the backup', () async {
    final repository = AnimeRepository([
      FakeSource((_) => throw StateError('bug')),
      FakeSource((_) => [anime(2, 'Backup')]),
    ]);
    expect(await repository.trending(), hasLength(1));
  });

  test('shows older data when every source fails, but not forever', () async {
    var now = DateTime(2026, 1, 1);
    var working = true;
    final AnimeDataSource source =
        FakeSource((_) => working ? [anime(1, 'Saved')] : throw offline);
    final repository = AnimeRepository([source], clock: () => now);

    await repository.trending();
    working = false;
    now = now.add(const Duration(hours: 1));
    expect((await repository.trending()).single.title, 'Saved');

    now = now.add(const Duration(hours: 24));
    await expectLater(repository.trending(), throwsA(isA<AnimeException>()));
  });

  test('removes duplicates and caches fresh results', () async {
    final source = FakeSource((_) => [anime(1, 'One'), anime(1, 'One')]);
    final repository = AnimeRepository([source]);

    expect(await repository.search('One'), hasLength(1));
    await repository.search(' one ');
    expect(source.calls, ['search:One']);
  });
}
