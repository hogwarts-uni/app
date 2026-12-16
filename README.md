# Asfaloth App (Flutter)

Flutter client for Asfaloth ("吃法"). Targets Android first, with an architecture that
can be extended to iOS later.

## Suggested structure

- `lib/app/`: application composition, routing, and theme.
- `lib/core/network/`: HTTP client, serialization, auth header integration.
- `lib/core/model/`: stable client-side domain models.
- `lib/core/designsystem/`: shared UI components and theme.
- `lib/feature/<name>/`: feature UI, state, and orchestration.
- `lib/core/testing/`: test utilities and fakes.

Keep UI widgets declarative, keep network/data concerns out of widgets, and isolate
platform-specific behavior behind adapters so the shared codebase stays iOS-ready.

## Local development

1. Install Flutter (stable channel) and run `flutter doctor`.
2. Run `flutter pub get`.
3. Run `flutter run` on an Android device/emulator.
4. Run `flutter analyze` and `flutter test` before opening a PR.

On Windows, keep temporary files and caches inside the workspace `.tmp/` where
possible; use `D:\tmp\asfaloth\` if a tool cannot be redirected. See the workspace
root `AGENTS.md`.

## API integration

Generate or implement the API client from the reviewed OpenAPI contract in
`hogwarts-uni/contracts`. Do not guess response fields. Keep base URLs
environment-specific and never embed server secrets (including LLM provider keys)
in the app.

## Authentication

Integrate with the existing auth service only after its mobile flow is specified.
Prefer platform-appropriate secure storage for refresh credentials. Do not store
long-lived credentials in plain preferences or logs.
