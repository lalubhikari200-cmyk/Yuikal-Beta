import 'anime_repository.dart';
import 'tenrai/tenrai_data_source.dart';

/// THE ONE PLACE where the anime API is chosen.
///
/// Sources are tried from first to last. To add a backup or switch APIs,
/// change only this list.
AnimeRepository createAnimeRepository() => AnimeRepository([
      TenraiDataSource(),
    ]);
