# Build & APK Compilation Instructions

## Joriy kompyuterda o‘rnatilgan muhit (`D:\DevTools`)
- **Microsoft OpenJDK 17:** `D:\DevTools\jdk17\jdk-17.0.21.1+2` (imzolangan, ishlayapti)
- **Android SDK:** `D:\DevTools\android-sdk` (`cmdline-tools;latest`, `platform-tools`, `platforms;android-34`, `build-tools;34.0.0`, barcha litsenziyalar tasdiqlangan)
- **Gradle:** `D:\DevTools\gradle-8.6` (ishlayapti)
- **Flutter SDK:** `D:\DevTools\flutter` (`3.50.2`, lekin ushbu Windows tizimidagi Device Guard siyosati imzolanmagan `dartvm.exe` va `gen_snapshot.exe` fayllarini bloklagani uchun `flutter` CLI bu mashinada ishlamaydi).

---

## 1. Native Android (Kotlin + Gradle) APK yig‘ish (ushbu kompyuterda ishlaydi)
```powershell
$env:JAVA_HOME = 'D:\DevTools\jdk17\jdk-17.0.21.1+2'
$env:ANDROID_HOME = 'D:\DevTools\android-sdk'
Set-Location 'D:\Phone Link\native_android'
& 'D:\DevTools\gradle-8.6\bin\gradle.bat' testReleaseUnitTest assembleRelease --no-daemon
Copy-Item 'D:\Phone Link\native_android\app\build\outputs\apk\release\app-release.apk' 'D:\Phone Link\release\EnglishLearningApp.apk' -Force
```

APK imzosini tekshirish:
```powershell
& 'D:\DevTools\android-sdk\build-tools\34.0.0\apksigner.bat' verify --verbose 'D:\Phone Link\release\EnglishLearningApp.apk'
```

## 2. Flutter loyihasini (`lib/`) Android uchun yig‘ish (Device Guard cheklovisiz kompyuterda)
```powershell
Set-Location 'D:\Phone Link'
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

## 3. iPhone (iOS `.ipa`) uchun yig‘ish
> [!IMPORTANT]
> Apple talabiga ko‘ra `.ipa` faylini faqat **macOS + Xcode** muhitida kompilatsiya qilish mumkin (Windows’da to‘g‘ridan-to‘g‘ri `.ipa` yig‘ilmaydi). Shu sababli loyihaga to‘liq `ios/` Xcode Runner va GitHub Actions workflow qo‘shilgan.

### A) Mac (macOS + Xcode) kompyuterda:
```bash
cd "Phone Link"
flutter pub get
cd ios && pod install && cd ..
flutter build ios --release
# Yoki Xcode'da ios/Runner.xcworkspace ni ochib Product -> Archive orqali iPhone'ga o'rnating
```

### B) Mac kompyutersiz (Windows’dan GitHub Actions orqali `.ipa` olish):
1. `D:\Phone Link` papkasini GitHub repozitoriysiga yuklang.
2. GitHub’da **Actions -> Build iOS (iPhone IPA) -> Run workflow** tugmasini bosing.
3. Tayyor `EnglishLearningApp-iOS-IPA` (`EnglishLearningApp_unsigned.ipa`) faylini yuklab olib, **Sideloadly / AltStore** yoki Xcode orqali iPhone’ga o‘rnating.


