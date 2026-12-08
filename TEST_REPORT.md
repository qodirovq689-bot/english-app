# Test Report — English Learning Platform (A1–C1)

- **Sana:** `2026-12-08`
- **Ishchi katalog:** `D:\Phone Link`

## 1. Bajarilgan va o‘tgan testlar

### A. Kontent auditi ([verify_content.py](file:///D:/Phone%20Link/scripts/verify_content.py))
- **Natija:** PASSED (0 xatolik)
- 5 CEFR daraja, 108 unit, 864 dars, 10 560 lug‘at, 864 grammatika, 9 504 mashq, 1 728 roleplay, 114 test, 1 728/1 728 MP3 audio.

### B. Gradle Kotlin Unit Testlari ([CoreEngineTest.kt](file:///D:/Phone%20Link/native_android/app/src/test/java/uz/englishlearning/app/CoreEngineTest.kt))
- **Buyruq:** `gradle.bat testReleaseUnitTest lintRelease assembleRelease --no-daemon`
- **Natija:** `BUILD SUCCESSFUL` (`3 tests, 0 failures, 0 errors, 0 skipped` — `0.071s`)
- **`lintRelease`:** PASSED (0 ta xatolik).

### C. Yakuniy APK tarkibi va imzosi ([EnglishLearningApp.apk](file:///D:/Phone%20Link/release/EnglishLearningApp.apk))
- **Fayl hajmi:** `239,747,970` bayt (**228.64 MB**)
- **`apksigner verify --verbose`:** `Verifies` (`v1 scheme: true`, `v2 scheme: true`, `Number of signers: 1`)
- **Ichki fayllar tekshiruvi:** `2,631` ta yozuv, jumladan `assets/english_learning.db` (siqilmagan `compress_type=0`), `classes.dex`, `classes2.dex` va **1 728 ta MP3** (`assets/audio/mp3/`, barchasi `compress_type=0`).

### D. Python yaxlitlik va integratsiya testlari ([test_platform_integrity.py](file:///D:/Phone%20Link/tests/test_platform_integrity.py))
- **Natija:** `Ran 5 tests in ... — OK` (SQLite jadvallari, foreign-key yaxlitligi, 1 728 MP3, JSON sxemalar, Flutter & Android manba fayllari hamda APK ichidagi DB/MP3 mavjudligi tasdiqlandi).

### E. Dart statik import tekshiruvi
- `lib/` va `test/` ichidagi barcha **34 ta `.dart` fayl** tekshirildi — **0 ta yetishmayotgan import**.

## 2. Muhit cheklovi tufayli ishga tushirilmagan tekshiruvlar
- `flutter pub get`, `flutter analyze`, `flutter test` ([srs_and_tutor_test.dart](file:///D:/Phone%20Link/test/srs_and_tutor_test.dart), [database_repository_test.dart](file:///D:/Phone%20Link/test/database_repository_test.dart)) — bu Windows kompyuterida Device Guard siyosati imzolanmagan `dartvm.exe` va `gen_snapshot.exe` fayllarini bloklagani uchun ishga tushirilmadi (`exit 4551`).
- `adb devices` orqali ulangan Android telefon/emulyator topilmadi, shu sababli APK qurilma UI da jonli ochib ko‘rilmadi.
