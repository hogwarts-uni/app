# Asfaloth App (Flutter)

Flutter client for Asfaloth ("吃法"). Targets Android first, with an architecture that
can be extended to iOS later.

## Project structure

- `lib/app/`: application composition, theme wrapper, preview wrapper.
- `lib/core/config/`: runtime configuration (local/remote API environments).
- `lib/core/auth/`: auth API client, controller, scope, and models.
- `lib/core/designsystem/`: colors and shared Material theme.
- `lib/feature/<name>/`: feature UI, state, and orchestration.
- `lib/previews.dart`: `@Preview` functions for `flutter widget-preview`.
- `lib/core/testing/`: test utilities and fakes (future).

Current feature skeleton:
- `feature/home`: shared header (teams, 吃法 brand, login placeholder/avatar) and bottom navigation with 拍摄 / AI; 5 taps on 吃法 opens developer mode.
- `feature/capture`: capture tab with energy budget, 3:4 viewfinder placeholder, meal picker, shutter, and photo stack.
- `feature/feed`: team photo stream placeholder opened by swiping up on 拍摄.
- `feature/ai`: AI assistant placeholder.
- `feature/auth`: login/register page wired to the backend auth API.
- `feature/profile`: 我的 page (personal overview, weight management, trend chart, weight/nutrition matrix).
- `core/designsystem/user_avatar.dart`: Dart port of `@ebichu-cc/auth` `avatarFor`.

Keep UI widgets declarative, keep network/data concerns out of widgets, and isolate
platform-specific behavior behind adapters so the shared codebase stays iOS-ready.

## Local environment (Windows)

Flutter SDK, JDK, and Android SDK are installed under the workspace `.tools/`
directory (outside git):

- Flutter: `D:\git\asfaloth\.tools\flutter`
- JDK 21: `D:\git\asfaloth\.tools\jdk-21.0.13.1+2`
- Android SDK: `D:\git\asfaloth\.tools\android-sdk`
- Chrome for Testing: `D:\git\asfaloth\.tools\chrome-win64`
- Pub cache: `D:\git\asfaloth\.tmp\pub-cache`
- Gradle cache: `D:\git\asfaloth\.tmp\gradle`

User environment variables are configured for `JAVA_HOME`, `ANDROID_HOME`,
`ANDROID_SDK_ROOT`, `PUB_CACHE`, `GRADLE_USER_HOME`, `TMP`, `TEMP`,
`CHROME_EXECUTABLE` (`chrome-flutter.exe` in the Chrome for Testing folder),
plus the Flutter/JDK/Android tool paths on `PATH`.
Restart the terminal / Zed after the environment was applied.

Verify:

```sh
flutter doctor -v
```

## Widget preview in browser

From `app/`:

```sh
flutter pub get
flutter widget-preview start
```

The previewer generates `.widget_preview/` (gitignored). Current previews are in
`lib/previews.dart`: `Home`, `Home / Logged in`, `Home / Over budget`, `Profile`,
`Login`, `Register`.

> On this Windows machine, Edge exits its launcher process immediately and
> Chrome's sandbox cannot access the portable executable, so
> `CHROME_EXECUTABLE` points to `chrome-flutter.exe`, a small wrapper that
> starts Chrome for Testing with `--no-sandbox`. This is for local widget
> preview only. As a fallback, run `flutter widget-preview start --web-server`
> and open the printed `http://localhost:<port>` URL manually.

## Build installable Android APK

```sh
flutter analyze
flutter test
flutter build apk --release
```

APK output:

```text
build/app/outputs/flutter-apk/app-release.apk
```

Install to a connected Android phone (USB debugging enabled):

```sh
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

App package name: `cc.ebichu.asfaloth` · launcher name: `吃法`.

> Release builds currently use the Flutter template debug signing key so the APK
> can be installed directly on a personal device. Configure a proper Android
> keystore before Play Store distribution.

## API integration

The auth client follows the reviewed OpenAPI contract in `hogwarts-uni/contracts`
(`openapi/openapi.yaml`). Do not guess response fields or embed server secrets
(including LLM provider keys) in the app.

API environments:

- Remote (default): `https://asfaloth.ebichu.cc`
- Local: `http://localhost:5173` (backend `pnpm run dev`)

Tap the centered `吃法` title 5 consecutive times to open developer mode and switch
the API base URL. Switching clears the in-memory login session.

## Authentication

- Logged out: header right shows a placeholder person icon that opens login/register.
- Logged in: header right shows the deterministic `avatarFor` avatar that opens the
  profile page.
- Login/register/logout call the backend auth contract with bearer tokens.
- Sessions are persisted through the `AuthSessionStore` adapter:
  - Android/iOS: `flutter_secure_storage` (Keystore / Keychain);
  - Web / widget-preview: browser `localStorage` so interactive preview login
    survives reloads (not equivalent to OS secure storage; production web should
    prefer the backend HttpOnly cookie);
  - Tests and seeded previews: in-memory adapter.
- Persisted sessions restore on startup when `expiresAt` is still valid; expired
  or malformed entries are cleared. Logout, 401 invalidation, and API environment
  switching clear the stored session.
- The profile page uses local mock health data until profile/health APIs exist; the
  record-weight action updates the page in memory.
