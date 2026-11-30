# Anime API badalna ya backup jodna

    Screens -> AnimeRepository -> AnimeDataSource -> Tenrai (ya koi aur)

1. `lib/data/<naam>/` me ek nayi class banao jo `AnimeDataSource` implement kare.
2. `lib/data/create_repository.dart` ki list me use jodo (pehla = main, baaki = backup).

Screens aur widgets badalne ki zaroorat nahi.

Dhyan rakho:
- Score 0-10 scale par do (AniList 0-100 deta hai).
- Id me sahi `AnimeIdSource` do. Dono sources MyAnimeList id de sakein to wahi use karo,
  taaki watchlist me ek anime do baar na aaye.
- Adult titles filter karo aur us API ki rate limit follow karo.
- Pehle us API ki terms padho. AniList ki terms anime tracker jaisi competing apps ko
  bina permission API use karne se rokti hain: https://docs.anilist.co/guide/terms-of-use
