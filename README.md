<div align="center">
    <img width="200" height="200" alt="logo3 1" src="https://github.com/user-attachments/assets/4b36e2b3-f077-4687-8e2d-8e0f87cc7f35" />
</div>

# Performance Tracker

A Flutter application for tracking training, nutrition, and overall fitness progress. Data is stored locally on device, with optional AI coaching that connects through your own API key.

## Features

- **Nutrition** — Log meals, track calories and macro/micronutrients, and review nutritional analysis over time.
- **Training** — Build routines, record workouts, monitor muscle fatigue, and receive training advice.
- **Activity** — A dashboard summarising daily activity and long-term journeys, with health data (such as steps) pulled from the device.
- **Coach** — An AI assistant for personalised guidance and reports, driven by a user-supplied model API key.
- **Profile & Journal** — Manage personal details and goals, and keep an encrypted private journal.

## Tech Stack

- **Framework:** Flutter (Dart SDK `^3.8.0`)
- **Local storage:** Hive
- **State/DI:** `get_it`
- **Charts:** `fl_chart`
- **Health data:** `health`, `permission_handler`
- **Security:** `encrypt`, `crypto`, `flutter_secure_storage`

## Getting Started

### Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) installed and configured
- An Android or iOS device/emulator, or a supported desktop platform

### Setup

```bash
# Install dependencies
flutter pub get

# Generate model/serialization code (Hive adapters)
dart run build_runner build --delete-conflicting-outputs

# Run the app
flutter run
```

This project pins Flutter 3.32.8 with fvm (`.fvmrc`): use `fvm flutter ...`.

### Backend and sign-in

Nutrition, training and profile data live in the Go backend (`pt_backend`),
hosted at `https://ptserver.redriver-772e9bcb.southindia.azurecontainerapps.io`.
Users can't change it in the app. To run against a local backend, build with
`--dart-define=API_BASE_URL=http://10.0.2.2:8080` (the host machine as seen
from the Android emulator).

Sign-in is Google through Auth0 (`auth0_flutter`). The first login opens a
profile form (prefilled from the Google account) that registers the user with
`POST /user/me`; later launches go straight in. Tokens are kept in secure
storage and refreshed automatically.

- Settings live in `lib/core/auth/auth0.config.dart` (domain, client ID, API
  audience, callback scheme). They can be overridden with `--dart-define`
  (`AUTH0_DOMAIN`, `AUTH0_CLIENT_ID`, `AUTH0_AUDIENCE`, `AUTH0_SCHEME`). The
  domain and scheme are also in `manifestPlaceholders` in
  `android/app/build.gradle.kts`; keep them in sync.
- The Auth0 Native application must allow these callback and logout URLs
  (app ID and scheme `com.agentsj.performancetracker`):
  - `com.agentsj.performancetracker://<domain>/android/com.agentsj.performancetracker/callback`
  - `com.agentsj.performancetracker://<domain>/ios/com.agentsj.performancetracker/callback`
- The backend's `AUTH0_DOMAIN` and `AUTH0_AUDIENCE` must match the app's.
- iOS needs a deployment target of 15.0 or later (auth0_flutter v3). If you
  generate a `Podfile`, set `platform :ios, '15.0'`.

### AI Coach

The Coach feature requires a model API key, which you provide from within the app under the AI management settings. No key is bundled with the project.

## Project Structure

```
lib/
├── main.dart            # App entry point and navigation
├── DI.dart              # Dependency injection setup
├── db.dart              # Hive database initialisation
├── models/              # Data models and generated adapters
├── repositories/        # Data access layer
├── services/            # Business logic and integrations
└── src/
    ├── components/      # Shared widgets
    └── features/        # Feature modules (Nutrition, Workout, Coach, Dashboard)
```

## Build

```bash
# Android
flutter build apk

# iOS
flutter build ios
```
## Contributing

Contributions are welcome and appreciated.

If you'd like to contribute:

1. Fork the repository.
2. Create a feature or bug-fix branch.
3. Make your changes and test them.
4. Submit a Pull Request with a clear description of your changes.

Please keep pull requests focused and follow the existing code style where possible.

For significant changes or new features, consider opening an issue first to discuss the proposal.
