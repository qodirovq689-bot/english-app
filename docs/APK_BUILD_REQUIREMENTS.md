# Android APK Build Requirements & Current Environment Status

## Current Machine Audit (2026-12-07)
Checked available build tools on this Windows host:
- **Available:** `python` (3.11), `git`, `cmake`, `dotnet` runtime (6/7/8 — no .NET SDK), Visual Studio 18 Professional.
- **Missing (required for APK compilation):**
  - Java Development Kit (JDK 17) — `java` / `javac` not found
  - Android SDK (`cmdline-tools`, `platform-tools`, `build-tools`, Android `platforms/android-34+`) — `ANDROID_HOME` not set, `sdkmanager`/`adb` not found
  - Flutter SDK & Dart (if building a Flutter app for `lib/`) — `flutter` / `dart` not found
  - Gradle / Node.js — not found
  - Note: `pip.exe` is currently blocked by Windows Application Control policy.

## Options to Produce `D:\Phone Link\release\*.apk`
1. **Flutter (recommended for `lib/` layout):**
   - Install JDK 17, Android SDK (Command-line Tools + Platform 34/35 + Build-Tools), and Flutter SDK.
   - Run `scripts/prepare_assets.py --extract-audio` to unpack the 1,728 MP3 files into `assets/audio/mp3/`.
   - Implement the Flutter UI in `lib/` reading `database/english_learning.db` via `sqflite`.
   - Build with `flutter build apk --release` and copy to `D:\Phone Link\release\english_learning_a1_c1.apk`.
2. **Native Android (Kotlin + Gradle):**
   - Install JDK 17 + Android Studio / Android SDK + Gradle.
   - Build Android project and output signed/release APK to `D:\Phone Link\release\`.
3. **Offline Web / PWA First (Immediate Local Alternative):**
   - If Android SDK installation is not desired right now, a full offline-ready app can still be built and tested locally in Python/HTML5, while keeping `lib/` ready for Flutter/Android compilation later.
