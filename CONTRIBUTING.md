# Contributing to CoreCraft

## Branch naming

| Scope | Pattern | Example |
|---|---|---|
| Customer feature | `feature/customer-xxx` | `feature/customer-booking-list` |
| Professional feature | `feature/pro-xxx` | `feature/pro-earnings-screen` |
| Backend feature | `feature/server-xxx` | `feature/server-quotation-api` |
| Bug fix | `fix/xxx` | `fix/otp-rate-limit` |

## Flow: `develop` → `main`

1. Branch off `develop`.
2. Open a PR against `develop`.
3. CI must pass (lint, typecheck, test).
4. `main` is the release branch — only hotfixes and release PRs merge directly.

## API-first for new endpoints

**Agree the OpenAPI spec before writing any code.**

1. Update `src/docs/registry.ts` (or add schemas to the relevant module).
2. Run `npm run openapi:export` and commit the updated `openapi/openapi.json`.
3. Open a draft PR for the spec change. Get sign-off from at least one client-side owner.
4. Only then implement the endpoint and the Flutter data layer in `client/packages/api_models`.

## Shared model changes

Schema changes that affect multiple modules or clients (User, ServiceRequest, Quotation) must be discussed in the PR description. Migrations are the responsibility of the author.

## Secrets

- **Never commit `.env`** or any file containing real credentials.
- Local `.env` files are gitignored. Use `.env.example` as the template.
- For staging/prod, use the CI/CD secrets vault — not repo secrets.

## cd to the right subdirectory

Client commands run from `client/`; server commands run from `server/`. Do not run `flutter` or `melos` from the repo root, and do not run `npm` or `node` from `client/`.
