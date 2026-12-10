# CoreCraft Mobile — Monorepo

> **"Trust is our Core"** — Home services marketplace for Pollachi & Coimbatore, India.

Two Flutter apps sharing code via a Melos monorepo:

| App | Package ID | Store name |
|-----|-----------|------------|
| `apps/customer_app` | `in.corecraft.customer` | CoreCraft |
| `apps/professional_app` | `in.corecraft.partner` | CoreCraft Partner |

## Folder structure

```
corecraft-mobile/
├── apps/
│   ├── customer_app/       # Customer-facing app
│   └── professional_app/   # Technician / partner app
├── packages/
│   ├── core/               # AppConfig, Dio, interceptors, Failure types, DI
│   ├── design_system/      # Theme, colors, typography, shared widgets
│   ├── auth/               # OTP auth — data / domain / presentation
│   ├── api_models/         # OpenAPI-generated models (see packages/api_models/README.md)
│   └── notifications/      # FCM + local notifications wrapper
├── .github/
│   ├── workflows/ci.yml
│   ├── CODEOWNERS
│   └── pull_request_template.md
├── melos.yaml
├── analysis_options.yaml
└── .gitignore
```

## Prerequisites

| Tool | Version |
|------|---------|
| Flutter | ≥ 3.24 (stable channel) |
| Dart | ≥ 3.5 |
| Melos | ≥ 8 (`dart pub global activate melos`) |
| Android Studio / VS Code | latest |

## Setup

```bash
# 1. Install Melos globally (once)
dart pub global activate melos

# 2. Install all package dependencies
melos bootstrap

# 3. Run code generation (injectable DI wiring, build_runner)
melos build_runner
```

## Running the apps

```bash
# Customer app — dev flavor
flutter run --flavor dev -t lib/main_dev.dart
# or via melos:
melos run:customer

# Professional / partner app — dev flavor
flutter run --flavor dev -t lib/main_dev.dart  # inside apps/professional_app
# or via melos:
melos run:pro
```

Flavors: `dev` | `staging` | `prod`  
Entry points: `lib/main_dev.dart` | `lib/main_staging.dart` | `lib/main_prod.dart`

## Building APKs

```bash
# Customer app
cd apps/customer_app
flutter build apk --flavor dev -t lib/main_dev.dart       # dev
flutter build apk --flavor staging -t lib/main_staging.dart  # staging
flutter build apk --flavor prod -t lib/main_prod.dart     # prod

# Professional app
cd apps/professional_app
flutter build apk --flavor dev -t lib/main_dev.dart
```

## Code generation (build_runner)

Required after cloning and whenever you add/change `@injectable`, `@freezed`, or `@JsonSerializable` annotations:

```bash
# Run in every package that needs it
melos build_runner

# Or inside a specific package
dart run build_runner build --delete-conflicting-outputs
```

## Firebase setup

Firebase is included as a dependency placeholder. To activate it:

1. Create a Firebase project at <https://console.firebase.google.com>.
2. Register both Android apps with their package IDs (`in.corecraft.customer`, `in.corecraft.partner`).
3. Download `google-services.json` and place it at:
   - `apps/customer_app/android/app/google-services.json`
   - `apps/professional_app/android/app/google-services.json`
4. For iOS, download `GoogleService-Info.plist` and place it at:
   - `apps/customer_app/ios/Runner/GoogleService-Info.plist`
   - `apps/professional_app/ios/Runner/GoogleService-Info.plist`
5. Run `flutterfire configure` in each app directory.
6. Uncomment the Firebase init lines in `lib/bootstrap.dart` of each app.
7. Uncomment the Google Services Gradle plugin in each app's `android/app/build.gradle.kts`.

> **Never commit** `google-services.json` or `GoogleService-Info.plist` — they are in `.gitignore`.

## iOS schemes (manual step)

Flutter product flavors require Xcode schemes for iOS. Since Xcode schemes cannot be fully
configured from the CLI, perform these steps manually in Xcode:

1. Open `apps/customer_app/ios/Runner.xcworkspace` in Xcode.
2. Product → Scheme → Manage Schemes.
3. Duplicate the existing `Runner` scheme three times; rename them `dev`, `staging`, `prod`.
4. For each scheme, edit the Run / Archive action and add an environment variable
   `FLUTTER_TARGET` pointing to the matching entry point
   (`lib/main_dev.dart`, `lib/main_staging.dart`, `lib/main_prod.dart`).
5. Repeat for `apps/professional_app/ios/Runner.xcworkspace`.

## Melos scripts

| Script | Description |
|--------|-------------|
| `melos bootstrap` | `flutter pub get` for every package |
| `melos analyze` | `flutter analyze` for every package |
| `melos format` | `dart format` for every package |
| `melos format:check` | Formatting check (no writes) — used in CI |
| `melos test` | `flutter test` for every package |
| `melos build_runner` | `build_runner build` for packages that need it |
| `melos run:customer` | Run customer app (dev flavor) |
| `melos run:pro` | Run professional app (dev flavor) |

## Environment config

| Flavor | `apiBaseUrl` |
|--------|-------------|
| `dev` | `http://10.0.2.2:3000/api/v1` (Android emulator → localhost) |
| `staging` | `https://staging-api.corecraft.in/api/v1` |
| `prod` | `https://api.corecraft.in/api/v1` |

See `packages/core/lib/src/config/app_config.dart`.
