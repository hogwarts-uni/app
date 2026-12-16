# App Agent Instructions

## Stack
- Flutter + Dart (Android first, designed to extend to iOS)
- State management: follow the project's agreed pattern (do not introduce a new one casually)
- Networking: HTTP client generated or modeled from the reviewed OpenAPI contract

## Architecture
- Keep widgets focused on rendering and user interaction.
- Put screen state and orchestration outside presentation widgets (ViewModels/controllers/state notifiers).
- Keep network and persistence code in data/repository layers.
- Reuse design-system components and theme.
- Follow existing feature/module conventions; discuss new architecture patterns before adopting them.
- Avoid platform-specific assumptions in shared code; isolate Android/iOS behavior behind platform adapters so iOS support stays feasible.

## API and auth
- Follow the reviewed OpenAPI contract in `hogwarts-uni/contracts`.
- Do not invent backend fields, status codes, or auth claims.
- Never embed Cloudflare API tokens, LLM provider keys, or other server-side secrets in the app.
- Keep environment URLs in build configuration, not scattered literals.
- Do not log access tokens, refresh tokens, or personal data.
- Use platform-appropriate secure storage for refresh credentials.

## Quality
- Add unit tests for state/controllers and data mapping.
- Add widget/integration tests for critical user journeys where practical.
- Run `flutter analyze`, `flutter test`, and relevant build checks.
- Report device/emulator testing separately from local unit tests.

## Cloudflare and organization
- All repositories belong to the `hogwarts-uni` GitHub organization.
- Cloudflare resources (Workers, D1, R2, Durable Objects) all belong to account `5cecff15026e2563fb5be47dece0997f`. Never embed API tokens or secrets in the app.

## Temporary files on Windows
- Keep temporary/scratch files under the workspace `.tmp/` (gitignored). If a tool insists on a path outside the workspace, use `D:\tmp\asfaloth\` and never `C:\Users\...\AppData\Local\Temp`.
- For Flutter/Dart on Windows, redirect caches when possible (`PUB_CACHE`, `GRADLE_USER_HOME`, `TMP`/`TEMP=D:\git\asfaloth\.tmp`).

## Issue tracking
- New features and bug fixes must be tracked by a GitHub Issue in `hogwarts-uni/project` before implementation. Reference the issue in the PR.
