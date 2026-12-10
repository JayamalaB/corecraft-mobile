# CoreCraft Mobile — Monorepo

> "Trust is our Core" — Home services marketplace for Pollachi & Coimbatore, India.

One repository containing the Flutter client apps, shared packages, and Node.js backend.

```
corecraft-mobile/
├── client/          Flutter monorepo (Melos workspace)
│   ├── apps/
│   │   ├── customer_app/      Customer-facing Flutter app
│   │   └── professional_app/  Partner / professional Flutter app
│   └── packages/
│       ├── core/              Networking, DI, error types
│       ├── design_system/     Colors, typography, shared widgets
│       ├── auth/              OTP auth BLoC + repository
│       ├── api_models/        Generated Dart models from OpenAPI spec
│       └── notifications/     Push notification service
└── server/          Node.js + TypeScript REST API
    └── src/
        ├── modules/           Feature modules (auth, catalogue, service-requests …)
        └── routes/            Express route groups
```

## Client (Flutter)

```bash
cd client

# First-time setup
dart pub get
melos bootstrap

# Run customer app (dev flavor)
melos run:customer

# Run professional app (dev flavor)
melos run:pro

# Analyze + test
melos analyze
melos test
```

## Server (Node.js)

```bash
cd server

# Start MongoDB + Redis
docker compose up -d

# Install, seed, run
npm install
cp .env.example .env   # fill in values
npm run seed
npm run dev

# API docs
open http://localhost:3000/api/docs

# Export OpenAPI spec (for client/packages/api_models codegen)
npm run openapi:export
```

## Development workflow

See [CONTRIBUTING.md](CONTRIBUTING.md).

After merging backend schema changes, regenerate Dart models:
```bash
cd client
melos build_runner
```
