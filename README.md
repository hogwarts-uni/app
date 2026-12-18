# Asfaloth App (Flutter)

Flutter client for Asfaloth ("吃法"). Targets Android first, with an architecture that
can be extended to iOS later.

## Project structure

- `lib/app/`: application composition, theme wrapper, preview wrapper.
- `lib/core/config/`: runtime configuration (`API_BASE_URL`, etc.).
- `lib/core/designsystem/`: colors and shared Material theme.
- `lib/core/model/`: stable client-side domain models (future).
- `lib/core/network/`: API client and auth header integration (future).
- `lib/feature/<name>/`: feature UI, state, and orchestration.
- `lib/previews.dart`: `@Preview` functions for `flutter widget-preview`.
- `lib/core/testing/`: test utilities and fakes (future).

Current feature skeleton:
- `feature/home`: shared header (teams, 吃法 brand, user avatar) and bottom navigation with 拍摄 / AI.
- `feature/capture`: capture tab with energy budget, 3:4 viewfinder placeholder, meal picker, shutter, and photo stack.
- `feature/feed`: team photo stream placeholder opened by swiping up on 拍摄.
- `feature/ai`: AI assistant placeholder.
- `feature/auth`: auth screen scaffold with login/register UI and endpoint hints.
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
`lib/previews.dart`: `Home`, `Auth / Login`, `Auth / Register`.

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

To point the app at another backend, pass a build-time define:

```sh
flutter build apk --release --dart-define=API_BASE_URL=https://staging.asfaloth.ebichu.cc
```

> Release builds currently use the Flutter template debug signing key so the APK
> can be installed directly on a personal device. Configure a proper Android
> keystore before Play Store distribution.

## API integration

Generate or implement the API client from the reviewed OpenAPI contract in
`hogwarts-uni/contracts`. Do not guess response fields. Keep base URLs
environment-specific and never embed server secrets (including LLM provider keys)
in the app.

## Authentication

Integrate with the existing auth service only after its mobile flow is specified.
Prefer platform-appropriate secure storage for refresh credentials. Do not store
long-lived credentials in plain preferences or logs.
