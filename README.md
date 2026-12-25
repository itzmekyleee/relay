# Relay

A personal YouTube + YouTube-Music player for Android. It streams audio/video
from YouTube using the official **YouTube IFrame Player API** (via the
`youtube_player_iframe` package), with a fully custom control UI, a
session-based queue and a Google-account-backed library.

### Features
- **Home tab** — instant, playable trending feed the moment you open the app
  (no searching required). When signed in, it blends in recent uploads from
  your subscriptions.
- **Custom playback UI** — play/pause, skip, seek, volume, and a persistent
  mini-player above the bottom nav. Playback continues while you browse.
- **Session queue ("Up Next")** with auto-advance, plus shuffle.
- **Music tab** — trending-music feed, music-only search, and a continuous
  **Music Radio** mode (shuffle + auto-advance forever).
- **Google Sign-In** connects your account for **Subscriptions**, **Liked
  videos**, **Playlists** and **Watch Later**.
- **Library + You tabs** — local watch history, and entry points for your
  personal YouTube content.
- **Alerts tab** — recent uploads from your subscriptions (polled; YouTube does
  not offer real push notifications to third-party apps).

### Getting a YouTube Data API v3 key (free, required for search & feeds)

1. Go to the [Google Cloud Console](https://console.cloud.google.com/).
2. Create a project (top-left project dropdown → **New Project**).
3. In that project, open **APIs & Services → Library** and search for
   **YouTube Data API v3**. Open it and click **Enable**.
4. Open **APIs & Services → Credentials** and click **+ Create Credentials →
   API key**. A new key is generated.
5. Put the key in a local `secrets.json` file at the repo root (this file is
   git-ignored — copy `secrets.example.json` to get started):

   ```json
   {
     "YOUTUBE_API_KEY": "YOUR_YOUTUBE_DATA_API_V3_KEY",
     "GOOGLE_WEB_CLIENT_ID": "YOUR_GOOGLE_WEB_CLIENT_ID",
     "INNERTUBE_API_KEY": "YOUR_INNERTUBE_API_KEY"
   }
   ```

   Restrict the key in Google Cloud Console (**API restrictions → YouTube Data
   API v3**) before shipping the app. Never commit `secrets.json`.

### Enabling Google Sign-In (for subscriptions / liked / playlists / watch later)

1. In the same project, open **APIs & Services → OAuth consent screen**.
   - Choose **External**, add a name + your email, and (recommended) add
     yourself as a **test user** while the app is in "Testing" mode.
2. Create an **Android OAuth client ID**:
   - **Credentials → + Create Credentials → OAuth client ID → Android**.
   - Package name: `com.turno.relay`.
   - Print your debug SHA-1 (copy it from the output):

     ```bash
     keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey \
       -storepass android -keypass android | grep -A1 SHA1
     ```

   - Create the client and note its ID (you don't paste the Android ID into
     code — Google Play services matches it by package name + SHA-1).
3. Create a **Web OAuth client ID**:
   - **Credentials → + Create Credentials → OAuth client ID → Web application**.
   - Copy the generated **Client ID** into `GOOGLE_WEB_CLIENT_ID` in your
     local `secrets.json`.

4. (Optional, for publishing) add your **release** keystore SHA-1 to the same
   Android OAuth client. Until you have a production signing key, the release
   build is signed with the debug key, so the debug SHA-1 works.

#### If Google Sign-In fails

- **"Google Sign-In is not configured"** — `GOOGLE_WEB_CLIENT_ID` was not
  passed at build/run time (or still has the `YOUR_...` placeholder). Run/build
  with `--dart-define-from-file=secrets.json`; when launching from Android
  Studio, add the same flag to **Additional run args** in the run
  configuration.
- **`clientConfigurationError` / "serverClientId must be provided"** — Android
  received no Web client ID. Check `GOOGLE_WEB_CLIENT_ID` in `secrets.json` and
  that the app was rebuilt after editing it.
- **`providerConfigurationError`** — Google Play services does not recognize
  this app. Make sure an **Android** OAuth client exists in the *same* Google
  Cloud project as the Web client ID, with package name `com.turno.relay` and
  the SHA-1 printed above. Both debug and the current release build use the
  debug keystore.
- **Consent / authorization failures after picking an account** — open
  **APIs & Services → OAuth consent screen**: the app should be External with
  your Google account listed as a **test user** while in Testing mode, and
  `https://www.googleapis.com/auth/youtube.readonly` should be present under
  **Data Access → Scopes**. Also confirm **YouTube Data API v3** is enabled in
  the project.

> Playback itself needs **no** key or sign-in — it uses YouTube's embedded
> player. The API key powers search + trending feeds; sign-in enables the
> personal library tabs.

### Local watch history

The YouTube Data API does **not** expose a user's YouTube watch history, so
Relay tracks history only for videos played *inside* the app (stored on device,
with a Clear option).

### Build

```bash
flutter pub get
flutter run --dart-define-from-file=secrets.json
flutter build apk --release --dart-define-from-file=secrets.json
```

The release APK is written to `build/app/outputs/flutter-apk/app-release.apk`.

### Limitations (deliberate / inherent)
- WebView-based player: no native lock-screen / notification media controls.
- No real-time push notifications (Alerts is a polled feed of subscription
  uploads).
- YouTube watch history isn't reachable via the public API — Relay records its
  own in-app history only.
- YT Music charts / mood-mix algorithms aren't exposed; Music uses category
  trending + playlists as the stand-in.