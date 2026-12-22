# WatchLog

A personal watch tracker for **movies, anime and TV series**, built with Flutter.
Search any title, add it to your list, track your progress episode by episode, and see
your watching habits as charts. Works offline as a guest, and syncs to the cloud once you sign in.

<p align="center">
  <img src="screenshots/demo.gif" width="300" alt="WatchLog demo: browsing, searching, tracking episodes and viewing stats">
</p>

## Screenshots

| Home | Search | Details |
|:---:|:---:|:---:|
| <img src="screenshots/home.png" width="250"> | <img src="screenshots/search.png" width="250"> | <img src="screenshots/detail.png" width="250"> |
| **My List** | **Profile & stats** | **Sign in** |
| <img src="screenshots/tracker.png" width="250"> | <img src="screenshots/profile.png" width="250"> | <img src="screenshots/auth.png" width="250"> |

## Features

- **Discover** – trending this week, popular movies and popular TV series on the home screen.
- **Search** – one search box for movies, TV series and anime. Results wait 300 ms after you stop typing, so the app does not call the API on every keystroke.
- **Details** – overview, cast, seasons and episodes, IMDb rating, and an **episode ratings** line chart for series.
- **Tracking** – every title has a status: *Watchlist*, *Watching*, *Completed* or *Dropped*. Movies are marked watched; series track the current season and episode and which episodes you have seen.
- **My List** – tabs for Watchlist, Watching, Completed and Dropped, sortable by date added, rating or title, with undo when you move or remove an entry.
- **Profile & stats** – movies watched, episodes watched and total watch time, a *content by type* chart, your recent activity, and **Export CSV** of the whole list.
- **Guest mode** – use the app without an account; everything is stored on the device.
- **Accounts & cloud sync** – sign up with email and password. On first sign-in you choose to import your guest list into the account or start fresh. After that every change is written locally and to the cloud.
- **Offline-first** – the list and IMDb ratings are cached on the device, so the app opens and shows your list without a connection.

## Tech stack

| Area | Technology |
|---|---|
| App | Flutter, Dart |
| State management | Riverpod |
| Local storage | Hive (watchlist, settings, IMDb rating cache) |
| Accounts & cloud database | Supabase (Auth + Postgres with Row Level Security) |
| Networking | Dio, with automatic retry on failed requests |
| Movie data | TMDB API (titles, seasons, cast), OMDB API (IMDb ratings) |
| API proxy | Cloudflare Worker (keeps API keys off the device) |
| Charts | fl_chart |
| Images | cached_network_image, shimmer loading placeholders |

## How it works

```
                ┌──────────────────────────┐
                │      Flutter app         │
                │  (Riverpod providers)    │
                └──────┬─────────┬─────────┘
                       │         │
        movie data     │         │  sign in / sync watchlist
                       ▼         ▼
     ┌──────────────────────┐  ┌───────────────────────┐
     │  Cloudflare Worker   │  │       Supabase        │
     │  adds TMDB/OMDB keys │  │  Auth + watch_entries │
     └─────┬──────────┬─────┘  └───────────────────────┘
           ▼          ▼
         TMDB        OMDB              Hive on device
                                    (offline cache, guest data)
```

- **API keys never ship in the app.** The app sends TMDB and OMDB requests to the Worker, which adds the keys (stored as Worker secrets) and forwards them.
- **Hive is the app's working copy.** Screens read from Hive. When signed in, every add, update and delete is also sent to Supabase.
- **Accounts stay separate.** On sign-in the account's cloud list replaces the local list; on sign-out the local list is cleared, so the next person starts clean.

## Project structure

```
lib/
├── core/        API client (Dio + retry), constants, theme, shared widgets
├── features/    one folder per screen: auth, home, search, detail, tracker, profile
├── models/      WatchEntry, MediaItem, SeasonDetail, CastCrew
├── providers/   Riverpod providers for auth, TMDB, IMDb, navigation, watchlist
├── services/    Hive database, Supabase, sync, TMDB, OMDB, IMDb cache
└── main.dart    app start-up: loads .env, Hive and Supabase
worker/          Cloudflare Worker that proxies TMDB and OMDB
```

## Security notes

- `.env` is git-ignored. Only `.env.example` with placeholders is committed.
- TMDB and OMDB keys exist only as Cloudflare Worker secrets.
- The Supabase anon key in the app is public by design; Row Level Security limits every user to their own rows.
