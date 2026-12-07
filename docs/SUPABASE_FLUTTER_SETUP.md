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

`SUPABASE_URL` must be the **project** URL shown by the dashboard's **Connect** button: `https://<project-ref>.supabase.co`. The SDK appends `/auth/v1`, `/rest/v1` and the other service prefixes itself. The app normalises a few common paste mistakes before initialising: it upgrades `http://` to `https://`, removes a trailing slash or an API prefix such as `/auth/v1`, and rewrites a dashboard address (`https://supabase.com/dashboard/project/<ref>`) to the project URL. Secret keys are refused at startup.

`SUPABASE_KEY` may be the publishable key (`sb_publishable_...`) or a legacy anon JWT. The older name `SUPABASE_PUBLISHABLE_KEY` is accepted as an alias.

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

The workflow (`build-apk.yml`) validates the shape of both values (without printing them) and passes them to the APK build step:

```yaml
flutter build apk --release \
  --dart-define=SUPABASE_URL=${{ secrets.SUPABASE_URL }} \
  --dart-define=SUPABASE_KEY=${{ secrets.SUPABASE_KEY }}
```

The build fails before compiling if `SUPABASE_URL` is a dashboard address or uses `http://`, or if the key is a `sb_secret_` key.

If the secrets are not set, the APK builds and runs fine — Supabase is just inactive.

---

## Troubleshooting: login fails with HTTP 405

`AuthException: Received an empty response with status code 405` means the
login `POST` reached a host that is not the project's Auth API. The Supabase
dashboard (`https://supabase.com/dashboard/...`) is a Next.js site: it answers
a `POST` with an empty **405**, which is exactly what the SDK reports. The
project's real endpoint answers the same request with a JSON error such as
`400 invalid_credentials`.

Fix: copy the **Project URL** from the dashboard's **Connect** dialog into
`SUPABASE_URL` (or the `SUPABASE_URL` repository secret), rebuild, and check
that the value looks like `https://<project-ref>.supabase.co`. A trailing
slash, a `/rest/v1` suffix or a browser dashboard address is now normalised
for you, and the APK workflow rejects the dashboard address outright.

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
