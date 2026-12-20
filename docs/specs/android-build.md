# Android APK build

## GitHub Actions

On pull requests, branch pushes and pushes of tags matching `vX.Y.Z` (three
decimal numbers), run Flutter analysis, the tests in `test/` and a universal
release APK build on Linux. Use Flutter 3.47.7, JDK 17 and Android SDK 37.
Keep the platform preview goldens as a local check. There is no iOS job.

Only a successful tag build can publish. For example, pushing `v0.8.1`
sets Android's version name to `0.8.1` and publishes
`ethergallop-v0.8.1.apk` on that tag's GitHub Release. The workflow run
number supplies the Android version code. Use a new tag for each release.
Mark releases as prereleases while the firmware uses a shared passkey.

### One-time signing setup

Protect release tags so only trusted maintainers can create them. In GitHub
Settings → Environments, create `android-release`, restrict deployments to
release tags and add these environment secrets.

| Secret | Value |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | Base64 of the private Android keystore (`base64 < release.jks`) |
| `ANDROID_KEY_ALIAS` | Signing key alias |
| `ANDROID_STORE_PASSWORD` | Keystore password |
| `ANDROID_KEY_PASSWORD` | Private key password |

Keep the keystore outside the repository and back it up. Android requires
the same signing key for updates. Switching from a local debug key requires
uninstalling the old app, which removes its local data.

The release job replaces the build's debug signature with the release
signature and verifies the APK before publishing. Missing or invalid
credentials block publication. Only this job needs repository write access.

## VS Code targets

Use **Tasks → Run Build Task** to choose Android or iOS in debug, profile
or release mode. The tasks in `.vscode/tasks.json` run `flutter build apk`
or `flutter build ios` with the selected mode. Android APKs land in
`build/app/outputs/flutter-apk/`. iOS builds use Xcode's configured signing.

For **Run and Debug**, select the matching Flutter device in the status bar
before launching. The platform labels in `.vscode/launch.json` do not switch
devices. Use physical devices for profile and release.

## Compile SDK upgrade · 2026-12-17

`android/app/build.gradle.kts` now sets `compileSdk = 37`. Flutter's default
of 36 failed both variants' AAR metadata checks because `flutter_reactive_ble`
5.6.0 depends on `reactive_ble_mobile` 5.6.0, which requires API 37 or higher.
`minSdk` and `targetSdk` still use Flutter defaults.

All three builds passed with Android Gradle Plugin 9.1.0, despite its recommended
maximum of API 36.

- `flutter build apk --debug --no-pub`
- `flutter build apk --profile --no-pub`
- `flutter build apk --release --no-pub`

Local release builds use the debug signing key.

## Built-in Kotlin migration · 2026-12-17

Set `android.builtInKotlin=true` with AGP 9.1.0. Keep Flutter's separate
`android.newDsl=false` setting. Upgraded `file_picker` 10.3.10 → 13.6.3 and
`share_plus` 12.0.2 → 13.3.1. Flutter no longer reports plugins applying
the legacy Kotlin Gradle plugin. The JDK native access warning is separate.

The [OTA picker](ota.md) uses `FilePicker.pickFile()`. Check the returned
filename for a case-insensitive `.bin` extension and require a local path.
Cancellation leaves the transfer idle. [Sharing](sharing.md) keeps the
existing `SharePlus.instance.share` calls and iPad anchor.

To roll back, restore the previous dependency constraints, Dart and Swift
lockfiles, Kotlin setting, picker code and test together, then run
`flutter pub get`. No app data migration is required.
