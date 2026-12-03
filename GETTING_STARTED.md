# Getting started

How to set up, run and build Performance Tracker. For what the app is, see the [README](README.md).

## Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install). The project pins Flutter 3.32.8 with [fvm](https://fvm.app/) (`.fvmrc`), so use `fvm flutter ...` for the commands below.
- An Android or iOS device or emulator.
- Optional: a local copy of the backend, [PT-Backend](https://github.com/AGENTSJ/PT-Backend), if you want to run against your own server.

## Setup

```bash
# Install dependencies
fvm flutter pub get

# Generate model and serialization code (Hive adapters)
fvm dart run build_runner build --delete-conflicting-outputs

# Run the app
fvm flutter run
```

## Backend

Nutrition, training and profile data live in the Go backend, [PT-Backend](https://github.com/AGENTSJ/PT-Backend). By default the app talks to the hosted server at
`https://ptserver.redriver-772e9bcb.southindia.azurecontainerapps.io`. Users can't change this in the app.

To run against a local backend, pass its URL at build time:

```bash
# 10.0.2.2 is the host machine as seen from the Android emulator
fvm flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080
```

The journal and AI Coach data (chats, reports, API keys) stay on the device in Hive and never go to the backend.

## Sign-in (Auth0)

Sign-in is Google through Auth0 (`auth0_flutter`). The first login opens a profile form, prefilled from the Google account, that registers the user with `POST /user/me`. Later launches go straight in. Tokens are kept in secure storage and refreshed automatically.

- Settings live in `lib/core/auth/auth0.config.dart` (domain, client ID, API audience, callback scheme). You can override them with `--dart-define`: `AUTH0_DOMAIN`, `AUTH0_CLIENT_ID`, `AUTH0_AUDIENCE`, `AUTH0_SCHEME`.
- The domain and scheme are also set in `manifestPlaceholders` in `android/app/build.gradle.kts`. Keep the two in sync.
- The Auth0 Native application must allow these callback and logout URLs (app ID and scheme `com.agentsj.performancetracker`):
  - `com.agentsj.performancetracker://<domain>/android/com.agentsj.performancetracker/callback`
  - `com.agentsj.performancetracker://<domain>/ios/com.agentsj.performancetracker/callback`
- The backend's `AUTH0_DOMAIN` and `AUTH0_AUDIENCE` must match the app's.
- iOS needs a deployment target of 15.0 or later (auth0_flutter v3). If you generate a `Podfile`, set `platform :ios, '15.0'`.

## AI Coach

The Coach needs a model API key, which you add in the app under the AI management settings. No key is bundled with the project.

## Project structure

```
lib/
├── main.dart            # App entry point and navigation
├── DI.dart              # Dependency injection setup
├── db.dart              # Hive setup for on-device data (journal, AI, logs)
├── core/
│   ├── api/             # HTTP client for the backend
│   ├── auth/            # Auth0 configuration and auth service
│   ├── models/          # Data models and generated adapters
│   ├── repositories/    # Data access layer
│   └── services/        # Business logic and integrations
└── src/
    ├── components/      # Shared widgets
    └── features/        # Feature modules: Nutrition, Workout, Dashboard,
                         # Coach, Journal, Onboarding
```

## Build

```bash
# Android
fvm flutter build apk

# iOS
fvm flutter build ios
```

Add `--dart-define` flags (see [Backend](#backend) and [Sign-in](#sign-in-auth0)) to build against a different server or Auth0 tenant.
