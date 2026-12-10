# Contributing to CoreCraft Mobile

## Branch naming

| Type | Pattern | Example |
|------|---------|---------|
| Customer feature | `feature/customer-<short-description>` | `feature/customer-service-request-flow` |
| Professional feature | `feature/pro-<short-description>` | `feature/pro-earnings-chart` |
| Bug fix | `fix/<short-description>` | `fix/auth-token-refresh-loop` |
| Chore / tooling | `chore/<short-description>` | `chore/update-dependencies` |
| Package change | `pkg/<package>-<description>` | `pkg/design-system-status-chip` |

## Git flow

```
main  ◄── staging ◄── develop ◄── feature/* / fix/* / chore/*
```

- Branch off `develop` for new work.
- Open a PR to `develop`; staging and main are updated via separate promotion PRs.
- Never push directly to `main` or `staging`.

## Commit messages (Conventional Commits)

```
<type>(<scope>): <short summary>

<body — optional>

<footer — optional, e.g. Closes #123>
```

**Types:** `feat` · `fix` · `chore` · `refactor` · `test` · `docs` · `ci` · `style`

**Scopes (examples):** `customer` · `pro` · `core` · `design-system` · `auth` · `notifications`

```bash
# Good examples
feat(customer): add service-request flow with quote comparison
fix(core): handle 401 during token refresh race condition
chore(ci): cache Flutter SDK between runs
```

## Pull request rules

1. All PRs require at least **one approval** from a code owner (see `.github/CODEOWNERS`).
2. Changes to `packages/` must be approved by **both developers**.
3. CI must be green (`format:check`, `analyze`, `test`) before merging.
4. Keep PRs small and focused; prefer multiple targeted PRs over one large one.
5. Use the PR template — fill in every section.

## Adding a new feature folder

Follow the existing pattern exactly:

```
lib/features/<feature_name>/
├── data/
│   ├── models/         # JSON/freezed models
│   └── repositories/   # Repository implementations
├── domain/
│   ├── entities/       # Pure Dart entities (no Flutter/framework deps)
│   ├── repositories/   # Abstract repository interfaces
│   └── usecases/       # Single-responsibility use cases
└── presentation/
    ├── bloc/           # BLoC events, states, bloc class
    └── screens/        # Screen widgets
```

Then:
1. Register any new `@injectable` classes by running `melos build_runner`.
2. Add a route in `lib/app/router.dart`.
3. Update the bottom-nav shell if the new screen is a top-level destination.

## Code style

- Run `melos format` before committing.
- Run `melos analyze` — no errors or warnings allowed.
- Keep generated files (`.g.dart`, `.freezed.dart`, `.config.dart`) out of commits — they are in `.gitignore` and must be regenerated locally via `melos build_runner`.
- Never commit Firebase config files.

## Shared package changes

When editing `packages/`:

1. Consider backward compatibility — both apps depend on these packages.
2. Run `melos bootstrap` after changing a pubspec.
3. Run `melos analyze` across the whole monorepo, not just the changed package.
4. Update the package's `CHANGELOG.md` (follow keep-a-changelog format).
