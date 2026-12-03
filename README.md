<div align="center">
    <img width="200" height="200" alt="logo3 1" src="https://github.com/user-attachments/assets/4b36e2b3-f077-4687-8e2d-8e0f87cc7f35" />
</div>

# Performance Tracker

Performance Tracker is a Flutter app for tracking training, nutrition and overall fitness progress in one place. You log what you eat and how you train, and the app turns that into daily summaries, long-term trends, muscle fatigue estimates and AI coaching.

This `main` branch is the online version of the app: you sign in with Google, and your nutrition, training and profile data is stored on the Performance Tracker backend so it follows you across devices. The backend is a separate Go service:

**Backend repository:** https://github.com/AGENTSJ/PT-Backend

The earlier local-only version, which keeps all data on the device, is on the [`pt-offline`](https://github.com/AGENTSJ/performance_tracker_2.0/tree/pt-offline) branch.

## Features

- **Nutrition**: log meals, track calories and macro- and micronutrients, and review your nutrition over time.
- **Training**: build routines, record workouts, monitor muscle fatigue and get training advice.
- **Activity**: a dashboard that summarises daily activity and long-term journeys, with health data such as steps read from the device.
- **Coach**: an AI assistant for personalised guidance and reports, using a model API key you supply.
- **Profile and journal**: manage your details and goals, and keep a password-protected private journal that stays on the device.

## Where your data lives

| Data | Stored |
| --- | --- |
| Nutrition, training, profile and goals | Backend ([PT-Backend](https://github.com/AGENTSJ/PT-Backend)), tied to your account |
| Journal | On the device, behind an in-app password (not encrypted on disk) |
| AI Coach chats and reports | On the device |
| AI model API key | On the device, encrypted (key held in secure storage) |

## Tech stack

- **App:** Flutter (Dart SDK `^3.8.0`, Flutter 3.32.8 pinned with fvm)
- **Sign-in:** Google through Auth0 (`auth0_flutter`)
- **Backend:** Go service, [PT-Backend](https://github.com/AGENTSJ/PT-Backend)
- **Local storage:** Hive, `flutter_secure_storage`
- **Dependency injection:** `get_it`
- **Charts:** `fl_chart`
- **Health data:** `health`, `permission_handler`
- **Encryption:** `encrypt`, `crypto` (used for the AI API key)

## Getting started

Setup, configuration (backend URL, Auth0, AI Coach), project structure and build steps are in **[GETTING_STARTED.md](GETTING_STARTED.md)**.

## Contributing

Contributions are welcome and appreciated.

1. Fork the repository.
2. Create a feature or bug-fix branch.
3. Make your changes and test them.
4. Open a pull request with a clear description of your changes.

Keep pull requests focused and follow the existing code style. For larger changes or new features, open an issue first to discuss the proposal. Changes that need new API endpoints also need a matching change in [PT-Backend](https://github.com/AGENTSJ/PT-Backend).

## License

Licensed under the Apache License 2.0. See [LICENCE](LICENCE).
