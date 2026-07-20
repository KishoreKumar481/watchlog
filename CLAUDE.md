# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

WatchLog is a Flutter (Android-only) personal watch tracker for Movies, Anime, and TV Series. Media metadata comes from TMDB; IMDB ratings come from OMDb. The app is **offline-first**: all user data lives locally on-device in Hive and is fully usable logged-out. Signing in with Supabase (optional) layers cross-device sync on top of the local store.

## Commands

```bash
flutter pub get                          # install dependencies
flutter run                              # run on device/emulator (needs .env, see below)
flutter analyze                          # lint / static analysis (flutter_lints)
flutter test                             # run all tests
flutter test test/widget_test.dart       # run a single test file
flutter build apk                        # release build (Android)
```

There is no code-generation step: Hive `TypeAdapter`s are written by hand (see `WatchEntryAdapter`), so `build_runner` is **not** used.

## Environment (.env)

`.env` is git-ignored, loaded first in `main()` via `flutter_dotenv`, and declared as a Flutter asset in `pubspec.yaml`. The app will not start without it — `SUPABASE_URL` / `SUPABASE_ANON_KEY` are dereferenced with `!` during `Supabase.initialize`. Keys:

- `TMDB_API_KEY`, `OMDB_API_KEY` — used only in direct mode.
- `API_BASE_URL` — if it contains `workers.dev`, the app runs in **proxy mode** (see API layer). Defaults to `https://api.themoviedb.org/3`.
- `SUPABASE_URL`, `SUPABASE_ANON_KEY` — required; back the auth + sync layer.

## Startup order (`main.dart`)

`dotenv.load` → `Supabase.initialize` → `DatabaseService.init()` (also opens the IMDB cache boxes) → `runApp`. `DatabaseService`/`ImdbCacheService`/`SupabaseService`/`SyncService` are all singletons that assume this order has run.

## Architecture

Layering, from UI down:

```
lib/features/*        screens (home, search, tracker, detail, profile, auth) — Riverpod widgets
lib/providers/*       Riverpod providers — the only thing screens talk to
lib/services/*        Tmdb/Omdb (network), Database/ImdbCache (Hive), Supabase/Sync (remote)
lib/core/api_client.dart   single Dio HTTP layer (ApiClient singleton)
lib/models/*          MediaItem/MediaDetail, WatchEntry, SeasonDetail, Credits
```

Screens never call services directly — they `ref.watch`/`ref.read` providers, which wrap the services.

### Navigation
`MainShell` (`main.dart`) is an `IndexedStack` of the 4 tab screens driven by `bottomNavIndexProvider`. Detail is the one named route (`/detail`), pushed with `{id, type, title}` and wrapped by `DetailScreenWrapper`, which keys the screen `type-id` to force a rebuild per media. Auth is pushed as a normal screen and `Navigator.pop`s itself on successful sign-in.

### API layer (`ApiClient`) — direct vs. proxy mode
`ApiClient` is a singleton wrapping Dio. `_isProxy` is true when `API_BASE_URL` contains `workers.dev`:
- **Direct mode**: API keys are appended as query params; OMDb hits `https://www.omdbapi.com` directly.
- **Proxy mode** (Cloudflare Worker): keys are omitted (the Worker holds them); TMDB paths are prefixed with `/3` and OMDb requests go to the proxy's `/omdb` route.

`RetryInterceptor` retries timeouts / connection errors / 5xx up to 2× with linear backoff, and rewrites proxy `429`s into a friendly "daily API limit reached" message.

### Local persistence (Hive)
`DatabaseService` opens three boxes:
- `watchlist` — `Box<WatchEntry>` (tracked media). `WatchEntry` uses `typeId: 0`.
- `imdb_cache` / `imdb_cache_ts` — IMDB rating cache + timestamps, owned by `ImdbCacheService`.

`watchlistProvider` (a `Notifier`) listens to the Hive box's `listenable()` and re-emits the whole list on any change, so any write through `DatabaseService` automatically propagates to the UI.

### Remote sync (Supabase)
Auth is optional and everything degrades gracefully when logged out (every sync call early-returns if `!isLoggedIn`). Wiring:
- `WatchlistNotifier` write methods (`addOrUpdate`, `delete*`, `updateStatus`, `markEpisodeWatched`) write to Hive **and** fire `unawaited(SyncService().pushAddOrUpdate/pushDelete(...))` — best-effort background push, not awaited, silently no-op offline.
- On sign-in, `AuthNotifier.signIn` kicks off `unawaited(SyncService().syncOnLogin())`: merge local + remote `watch_entries` keyed by `tmdbId`, **last-write-wins by `lastUpdated`**, then clear+rewrite the local box and upload any locally-newer entries.
- Supabase table is `watch_entries` with conflict target `user_id,tmdb_id`. All Supabase/Sync failures are swallowed (empty `catch`) so sync never breaks local use.

## Domain conventions

- **Status: stored value ≠ displayed label.** Storage uses `plan_to_watch`, `watching`, `completed`, `dropped`; the UI shows `Watchlist`, `Watching`, `Completed`, `Dropped`. Map via `AppConstants.statusLabel()` / the `statusLabels`/`statusValues` lists in `core/constants.dart` — note the two lists are **not** in the same order.
- **Anime is not a TMDB type.** TMDB only has `movie`/`tv`. Anime is derived: a `tv` item whose `genreIds` contains `AppConstants.animeGenreId` (16, Animation). Anime search/detail uses the `tv` endpoints and then filters by genre.
- **IMDB ratings are cached 7 days.** `ImdbCacheService.batchFetchImdbRatings` serves fresh cache hits immediately, then fetches only stale/missing ids in batches of 5 (with a cancellation hook) and calls `onUpdate` progressively. A stored rating of `-1` is a sentinel for "looked up, none found" (distinct from "not yet looked up").
- **Watch-time is estimated**, not real: `totalWatchTimeMinutes` assumes 120 min/movie and 24 min/episode (`DatabaseService`).
- **`WatchEntry` has three serialization forms — keep them in sync when adding a field:** the binary `WatchEntryAdapter` (Hive), `toJson`/`fromJson` (export/import), and `toSupabase`/`fromSupabase` (snake_case remote rows). The adapter must stay backward-compatible with already-stored data — see the `-1`/try-catch guards for `completedDate` and `userId`.
