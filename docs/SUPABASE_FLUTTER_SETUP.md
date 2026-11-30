# YUIKAL — Supabase Flutter Wiring

This document explains how credentials reach the app without being hardcoded or committed to Git.

## How it works

Supabase credentials are **compile-time constants** supplied with `--dart-define`.  
In Dart code they appear as:

```dart
const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _supabaseKey = String.fromEnvironment('SUPABASE_KEY');
```

If either value is empty the app starts normally and Supabase is simply inactive (the anime browsing and search still work via the Tenrai API). This is how tests and plain `flutter run` work without credentials.

---

## Local development

1. Copy the template:
   ```bash
   cp dart_defines/local.json.example dart_defines/local.json
   ```

2. Open `dart_defines/local.json` and fill in real values:
   ```json
   {
     "SUPABASE_URL": "https://xxxxxxxxxxx.supabase.co",
     "SUPABASE_KEY": "sb_publishable_xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx"
   }
   ```
   Get both from the Supabase dashboard → **Connect** button (or **Settings → API Keys**).  
   Use the **publishable key** only. Never put the secret/service-role key here.

3. Run with credentials compiled in:
   ```bash
   flutter run --dart-define-from-file=dart_defines/local.json
   ```

`dart_defines/local.json` is in `.gitignore` — it will never be committed.

---

## GitHub Actions CI

Add two **repository secrets** (GitHub → repo → Settings → Secrets → Actions):

| Secret name | Value |
|---|---|
| `SUPABASE_URL` | `https://xxxxxxxxxxx.supabase.co` |
| `SUPABASE_KEY` | `sb_publishable_…` |

The workflow (`build-apk.yml`) passes them to the APK build step:

```yaml
flutter build apk --debug \
  --dart-define=SUPABASE_URL=${{ secrets.SUPABASE_URL }} \
  --dart-define=SUPABASE_KEY=${{ secrets.SUPABASE_KEY }}
```

If the secrets are not set, the APK builds and runs fine — Supabase is just inactive.

---

## Accessing the client in Dart code

Import the safe accessor — never import `Supabase.instance` directly:

```dart
import 'package:yuikal/data/supabase/supabase_client.dart';

final client = supabaseClient;
if (client == null) return; // not initialised (no credentials / not signed in)

final rows = await client.from('watchlist_entries').select();
```

---

## What is NOT done yet (next steps)

- Authentication screens (sign-up, sign-in, sign-out)
- Watchlist / episode progress services
- Profile & preferences services
