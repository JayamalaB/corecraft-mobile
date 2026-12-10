# CoreCraft Server

Node.js + TypeScript backend for the CoreCraft home-services marketplace.

## Quick start

```bash
# Start MongoDB + Redis
docker compose up -d

# Install dependencies
npm install

# Copy env and fill in values
cp .env.example .env

# Seed categories and sample data
npm run seed

# Start dev server (hot reload)
npm run dev
```

**API docs:** http://localhost:3000/api/docs  
**Health:** http://localhost:3000/api/v1/public/health

## Commands

| Command | Description |
|---|---|
| `npm run dev` | Start dev server with hot reload |
| `npm run build` | Compile TypeScript → dist/ |
| `npm start` | Run compiled production build |
| `npm run lint` | Run ESLint |
| `npm run typecheck` | TypeScript type check (no emit) |
| `npm test` | Run all tests with Vitest |
| `npm run seed` | Seed MongoDB with categories and sample data |
| `npm run openapi:export` | Generate openapi/openapi.json |

## Architecture

```
src/
├── config/        env, db, redis
├── modules/       feature modules (model + service + schema + types)
├── routes/        Express routers (public, auth, customer, professional, admin)
├── shared/        middleware, errors, utils, provider interfaces
├── sockets/       Socket.IO setup
├── jobs/          BullMQ workers
└── docs/          OpenAPI registry
```

Modules never reach into another module's collection directly — they call that module's service.

## Implemented vs stubbed

**Implemented:**
- `GET /api/v1/public/health` — health check
- `GET /api/v1/public/catalogue` — list categories + services
- `GET /api/v1/public/app-config` — min app versions
- `POST /api/v1/auth/otp/send` — send OTP (rate-limited 3/10min)
- `POST /api/v1/auth/otp/verify` — verify OTP, issue JWT pair
- `POST /api/v1/auth/refresh` — rotate refresh token
- `POST /api/v1/auth/logout` — revoke refresh token
- Booking state machine with full transition table and unit tests

**Stubbed (return 501):**
- All `/customer/*` routes
- All `/professional/*` routes
- All `/admin/*` routes

**Provider mocks (replace for production):**
- SMS → `src/shared/providers/sms.provider.ts` → MSG91
- Push → `src/shared/providers/push.provider.ts` → FCM (Firebase Admin SDK)
- Payment → `src/shared/providers/payment.provider.ts` → Razorpay
- Storage → `src/shared/providers/storage.provider.ts` → AWS S3
