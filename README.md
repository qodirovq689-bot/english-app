# Ingliz Tili A1–C1 (Offline-First Android App)

O‘zbek tilida so‘zlashuvchi foydalanuvchilar uchun **A1 dan C1 gacha** 864 ta dars, 108 ta unit, 10 560 ta so‘z, 864 ta grammatika mavzusi, 9 504 ta interaktiv mashq, 1 728 ta AI roleplay, 864 ta AI tutor topshirig‘i, 114 ta test va 1 728 ta oflayn MP3 audio faylni o‘z ichiga olgan to‘liq offline-first Android ilovasi.

## Tayyor APK fayli
- [EnglishLearningApp.apk](file:///D:/Phone%20Link/release/EnglishLearningApp.apk) (**228.64 MB**, imzolangan va tasdiqlangan `v1+v2` Android APK; ichida to‘liq `english_learning.db` va 1 728 ta MP3 audio mavjud).

## Loyiha tuzilmasi (`D:\Phone Link`)
- `english_learning_platform/` — asl A1–C1 o‘quv materiallari (faqat o‘qish uchun, o‘zgartirilmagan).
- `content/` — [content_catalog.json](file:///D:/Phone%20Link/content/content_catalog.json) va `schemas/` JSON sxemalari.
- `database/english_learning.db` — to‘liq SQLite ma’lumotlar bazasi (14.43 MB).
- `assets/` — ilova ikonalari, CEFR daraja nishonlari, `audio/audio_index.json` va 1 728 ta MP3 (`assets/audio/mp3/`).
- `native_android/` — **Native Android (Kotlin + Gradle 8.6 + Material 3)** loyihasi (yakuniy APK shu loyihadan yig‘ilgan).
- `lib/`, `pubspec.yaml`, `android/`, `ios/`, `test/` — **Flutter** kross-platform (Android + iPhone/iOS) kodi va Xcode Runner (`ios/`).
- `.github/workflows/build_ios.yml` — Mac kompyuterisiz GitHub Actions orqali iPhone `.ipa` yig‘ish ssenariysi.
- `scripts/` — kontent auditi, DB build va audio chiqarish skriptlari.
- `tests/` — Python integratsiya va yaxlitlik testlari.
- `reports/`, `CONTENT_AUDIT_REPORT.md`, `BUILD_INSTRUCTIONS.md`, `TEST_REPORT.md`, `KNOWN_LIMITATIONS.md`, `PROJECT_PROGRESS.json`.
