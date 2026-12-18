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
- `feature/capture`: capture tab with energy budget, 3:4 live camera viewfinder, meal picker, shutter, photo stack, confirmation drawer, and post creation. See `Capture and posting` below.
- `core/posts`: post models and API client for upload/create/list/get/like.
- `feature/feed`: team photo feed pulled up from the bottom on 拍摄 (keeps bottom tabs); vertical full-page posts with horizontal photo carousel, stats/tags, and likes.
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

## CI builds and APK archive

The `App CI` workflow (`.github/workflows/ci.yml`) runs `flutter analyze` and
`flutter test`, then builds APKs:

- `pull_request`: builds the debug APK only.
- `push` to `main`: builds both debug and release APKs.
- `workflow_dispatch`: choose `debug`, `release`, or `both`.

Each built APK is renamed to
`asfaloth-android-<debug|release>-<version>-<short-sha>.apk` and uploaded as a
GitHub Actions artifact named
`asfaloth-android-<debug|release>-<version_name>-<short-sha>`.

On `main` pushes and manual runs, the same APK is also archived to the
Cloudflare R2 bucket `asfaloth` at:

```text
builds/android/<debug|release>/asfaloth-android-<debug|release>-<version>-<short-sha>.apk
```

The upload uses the repository secret `CLOUDFLARE_API_TOKEN` with the pinned
account ID `5cecff15026e2563fb5be47dece0997f` via
`wrangler r2 object put`. If the secret is unavailable (for example on fork pull
requests), the workflow warns and skips the R2 upload while keeping the GitHub
artifact.

Android `versionName` comes from `pubspec.yaml` (`0.1.0`). CI overrides
`versionCode` with `flutter build apk --build-number <github.run_number>` so each
workflow run gets a monotonically increasing version code.

CI signs both debug and release APKs with the stable keystore configured through
GitHub Secrets (see `Android signing` below) so updates work across builds. If
the signing secrets are missing, the workflow warns and falls back to a
temporary debug signature.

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

> Without `android/key.properties`, local debug and release builds fall back to
> the Flutter template debug signing key. Configure a stable keystore to make
> local and CI builds update-compatible.

## Android signing

Create one stable keystore and keep it out of git (the repo ignores `*.jks`,
`*.keystore`, and `android/key.properties`). Losing it prevents updating an
installed app.

1. Generate a keystore (JDK `keytool` is on `PATH` after the local setup):

   ```sh
   keytool -genkeypair -v \
     -keystore asfaloth-upload.jks \
     -alias asfaloth \
     -keyalg RSA -keysize 2048 -validity 10000 \
     -storetype PKCS12
   ```

   Use a strong store password; use the same value for the key password (or
   press Enter where PKCS12 allows it).

2. Base64-encode the keystore:

   ```sh
   # Git Bash / Linux / macOS
   base64 -w 0 asfaloth-upload.jks > asfaloth-upload.b64
   ```

   ```powershell
   # PowerShell alternative
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("asfaloth-upload.jks")) |
     Set-Content -NoNewline asfaloth-upload.b64
   ```

3. Add secrets in `hogwarts-uni/app` → **Settings → Secrets and variables →
   Actions → New repository secret**:

   | Secret | Required | Notes |
   | --- | --- | --- |
   | `ANDROID_KEYSTORE_BASE64` | Yes | Single-line contents of `asfaloth-upload.b64` |
   | `ANDROID_KEYSTORE_PASSWORD` | Yes | Keystore / store password |
   | `ANDROID_KEY_ALIAS` | No | Defaults to `asfaloth` when omitted |
   | `ANDROID_KEY_PASSWORD` | No | Defaults to `ANDROID_KEYSTORE_PASSWORD` |

   Or with GitHub CLI:

   ```sh
   gh secret set ANDROID_KEYSTORE_BASE64 --repo hogwarts-uni/app < asfaloth-upload.b64
   gh secret set ANDROID_KEYSTORE_PASSWORD --repo hogwarts-uni/app
   # Optional:
   gh secret set ANDROID_KEY_ALIAS --repo hogwarts-uni/app --body asfaloth
   gh secret set ANDROID_KEY_PASSWORD --repo hogwarts-uni/app
   ```

   Delete the local `.b64` file after adding the secret.

4. Optional local signing: copy the keystore to `android/keystore.jks` and create
   the gitignored `android/key.properties`:

   ```properties
   storeFile=keystore.jks
   storePassword=your-store-password
   keyAlias=asfaloth
   keyPassword=your-key-password
   ```

5. If a device has an app installed with a different signature (for example an
   older CI build), uninstall it once before installing a newly signed build:

   ```sh
   adb uninstall cc.ebichu.asfaloth
   ```

## API integration

The auth client follows the reviewed OpenAPI contract in `hogwarts-uni/contracts`
(`openapi/openapi.yaml`). Do not guess response fields or embed server secrets
(including LLM provider keys) in the app.

API environments:

- Remote (default): `https://asfaloth.ebichu.cc`
- Local: `http://localhost:5173` (backend `pnpm run dev`)

Tap the centered `吃法` title 5 consecutive times to open developer mode and switch
the API base URL. Switching clears the in-memory login session.

## Team photo feed

Swiping up on the capture tab slides the photo feed up from the bottom inside the
shell while keeping the bottom `拍摄 / AI` tabs visible. The top-left team icon
and account flows are unaffected.

- Posts are fetched from `GET /api/v1/posts?team=true&limit=5` (members of the
  current user's teams) newest first, with cursor pagination near the end.
- Each vertical page is one post: full-screen horizontal photo carousel, meal
  label, calories, sample nutrition tags, photo slider, and a right-side like
  button/count (`PUT/DELETE /api/v1/posts/{id}/like`; liked state uses a red
  background).
- Bottom-left info follows the compact feed layout: author avatar, display name,
  team name pill, `今天/昨天/日期 HH:mm · 餐别`, large calorie number with
  `千卡` and `占今日预算 N%`, then nutrient pills (`蛋白 N 克`, `碳水 N 克`,
  `脂肪 N 克`, sample data) and the photo slider.
- The bottom tabs stay visible; tapping a tab or the down-chevron closes the feed.

## Teams

Tapping the header team icon opens the full page `饮食男女` (not a sheet):

- Team list shows each joined team's name and overlapping left-to-right member
  avatars; tapping opens a detail sheet with avatars in a grid, the reusable
  invite code with a copy button, and a founder-only regenerate action.
- The top-right filled invite-code icon opens a sheet to enter an invite code
  and join a team.
- The dashed `创建团队` entry matches team item height and opens a create-team
  sheet (unique team name).
- API client lives in `lib/core/teams/`; page lives in `lib/feature/teams/`.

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

## Capture and posting

Flow is specified in `hogwarts-uni/project` `product/capture-post-flow.md`.

- Capture requires login; logged-out users are prompted and routed to auth.
- Native Android/iOS uses the `camera` plugin with a 3:4 cover-cropped live preview,
  shutter capture, and thumbnail strip (up to 9 photos). Captured thumbnails can
  be dragged down to the bottom delete zone to remove them.
- Web / widget-preview does not init the native camera plugin; tapping the
  viewfinder opens the browser file picker (`multiple`, JPEG/PNG/WebP).
- After the first photo, a `✅` button appears next to the shutter. Tapping `✅`
  or long-pressing the shutter (~800 ms progress ring) opens the confirmation
  drawer.
- The drawer selects meal type, shows a tilted/staggered photo row, and lets each
  photo independently pick calories (0–3000, 5-kcal steps). Tapping a photo brings
  it forward with an accent border, shows the per-photo slider, and shows a
  top-right `×` delete action (larger hit area than the icon).
- On confirm, photos upload to `POST /api/v1/uploads/photos` then the post is
  created with `POST /api/v1/posts`. Successful uploads are reused on retry within
  the same capture session; failures keep the drawer open with an error.

Permissions:
- Android: `android.permission.CAMERA` (runtime permission handled by `camera`).
- iOS: `NSCameraUsageDescription` and `NSMicrophoneUsageDescription` in
  `ios/Runner/Info.plist`.

Testing notes: inject `CaptureMediaSource` fakes in widget tests instead of using
native camera channels (`test/support/fakes.dart`).

## My Meals

- The capture tab icon next to the shutter shows the first photos of the two
  most recent own posts, slightly tilted/staggered (latest on top; missing slots
  use dashed placeholders). Tapping it opens `我的三餐`.
- `我的三餐` loads own posts in pages of 3 (`GET /api/v1/posts?mine=true&limit=3`)
  and loads the next page only near the bottom of the scroll.
- Posts are grouped by local date newest first (`今天`, `昨天`, or
  `12 月 16 日 周三`) with the day's total calories on the right.
- Each meal card auto-loops through its photos with a bottom gradient, meal type
  label bottom-left, and calories bottom-right. Tapping opens a detail drawer
  where swiping photos updates placeholder protein/carbs/fat/fiber percentages
  of daily intake; a close button is at the bottom.
- The top-right date picker supports a single day or a date range and resets the
  list to that range.
