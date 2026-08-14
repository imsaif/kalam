# Kalam

Offline-first Android app that helps out-of-school children in rural Telangana
learn to read and count. A literate teenager runs a 20-minute session for five
children, guided step by step by the app.

## Three inviolable rules

1. **No AI-generated text ever reaches a child.** The planner selects and orders
   IDs from a human-written, human-recorded activity bank. If an ID is not in
   the bank, the plan is rejected.
2. **A session, once started, never depends on the network.** The UI never waits
   on a network call; sync happens through WorkManager, never in a screen. A
   teen with five children in front of them cannot have the session die because
   signal dropped. Setup is the one exception: first run may need a connection
   to fetch the roster and content beyond the bundled starter pack.
3. **No child PII leaves the device.** The server sees pseudonymous IDs only.
   There is no login, no phone number, no email, no photo, no voice recording.

## Hard constraints

- `minSdk 24`, `compileSdk 36`, JDK 17. Target device: 2 GB RAM, Android 11 class.
- APK under 25 MB. Cold start under 2 seconds.
- `CAMERA`, `RECORD_AUDIO` and `ACCESS_FINE_LOCATION` must never appear in the
  manifest. A PreToolUse hook blocks edits that add them.
- No free-text input field anywhere in the app. No chat, no comments.
- Telugu only in v1. Strings and audio live in a swappable language pack.

## Commands

| Task | Command |
|---|---|
| Unit tests | `./gradlew :app:testDebugUnitTest` |
| Build debug APK | `./gradlew :app:assembleDebug` |
| Instrumented tests | `./gradlew :app:connectedDebugAndroidTest` |
| Boot emulator | `scripts/emulator-boot.sh` |
| Radio off / on | `scripts/emulator-net.sh airplane-on` / `airplane-off` |
| APK budget check | `scripts/apk-budget.sh` |
| Validate activity bank | `node tools/validate-activities.mjs content/activities` |
| Run full local CI | `scripts/ci-local.sh` |

## Layout

- `app/` single Android module, Kotlin + Compose
- `content/activities/` the activity bank, one JSON file per activity
- `tools/` Node tooling, including the activity schema validator
- `scripts/` emulator and budget shell scripts
- `docs/superpowers/specs/` design specs. Read the current one before changing behavior.
