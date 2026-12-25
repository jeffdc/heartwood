# Accounts: one login for both apps

Oak Compendium's login (a password and a second factor, no sign-up, accounts made by setup link, agent API tokens) becomes a heartwood package, `heartwood_accounts`, so Gallformers can replace Auth0 with it and both apps share one copy of code that has to be right. The apps' own plans: Oak Compendium's `docs/plans/accounts-from-heartwood.md` (it moves onto the package; nothing changes for editors) and Gallformers' `docs/plans/replace-auth0.md`, on `taxogall` (it adopts the package in place of Auth0).

## Why heartwood

Login isn't domain code. Both apps need the same thing, and a fix to it has to reach both. That is what heartwood is for: Oak Compendium's decisions (2026-11-25, 2026-11-26) moved shared code here after copies drifted, and kept domain modules copied. This narrows that decision; domain modules stay copied.

## Scope

What moves from Oak Compendium (`Oaks.Accounts`, `OaksWeb.UserAuth` and `OaksWeb.LoginLimiter` today), with nothing app-specific left in it:

- **Passwords:** Argon2id. The password check runs whether or not the email exists, so timing doesn't reveal which emails do.
- **The second factor:** TOTP codes (NimbleTOTP, one period of drift either way, a used code and every earlier one refused) and single-use recovery codes, stored as SHA-256 hashes.
- **Encryption at rest:** `SecretBox` (AES-256-GCM, with a context bound in as associated data and a version byte) for TOTP secrets.
- **Tokens:** session tokens (hashed, 14 days, reissued weekly), setup tokens (hashed, single use) and agent API tokens (hashed, named, scoped, expiring), with the functions that issue, check and revoke them.
- **Setup and recovery:** a setup link for an email, and completing it: the password, enrolling the authenticator, recovery codes shown once, every other session ended and the user's agent tokens deleted.
- **The web side:** logging in and out, the session into a user, requiring a logged-in user, sudo mode for sensitive settings, ending a user's LiveView sessions, and the on_mount hook.
- **Rate limits:** per client IP and per account, for each login step, counted in memory with Hammer. Oak Compendium's flaky limiter test (its counts survive between runs) is fixed as the limiter moves.

Not in scope: passkeys (in Oak Compendium's backlog; they would come here, for both apps), sign-up, sending email, and each app's roles and scope.

## Decisions

- **A third package**, `heartwood_accounts` in `accounts/` (`Heartwood.Accounts.*`), a runtime dependency pinned by tag like `heartwood_ui`.
- **The app owns its users table and `User` schema; the package owns the token, recovery-code and API-token tables.** The app's schema takes the login fields (`email`, `hashed_password`, `totp_secret`, `totp_last_used_at`) from the package in one line, and keeps its own fields beside them (Gallformers' profile and roles).
- **Settings, never app modules:** the repo, the user schema, the encryption key, the API token prefix and scopes (`oak_`, `materials:read` and `packages:submit` in Oak Compendium), the setup link's lifetime (15 minutes in Oak Compendium; Gallformers' curators need longer), the rate limits and the function that gives the client IP.
- **SQLite and Postgres:** the package's migrations, called from an app's own migration (as Oban's are), and its queries work on both: Oak Compendium runs SQLite, Gallformers Postgres. Its tests run against both, locally and in CI.
- **The first migration reproduces Oak Compendium's tables as they are**, so Oak Compendium moves with no data migration and every password, authenticator, recovery code and agent token keeps working.
- **Each app keeps its own pages and controllers**, in its own design system. Every security decision (what is checked, in which order, what is stored, what is logged) is in the package; the controllers call it and render.
- **Release:** a new package with its README's "Contract" and a CHANGELOG, released as the next minor version. Oak Compendium moves onto it first, which shows the move changed nothing; Gallformers adopts it on `taxogall` afterwards.

## Open

- Whether the dev-only one-click login comes from the package or stays in each app. Leaning: each app's own, since it picks the app's roles.
- How the Postgres tests get a database, in the Nix shell and in CI.
