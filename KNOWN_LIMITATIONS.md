# Known Limitations & Environment Constraints

1. **Windows Device Guard / Smart App Control cheklovi (Flutter CLI) va iOS (`.ipa`) talabi:**
   - `D:\DevTools\flutter` (`3.50.2`) o‘rnatildi, biroq bu Windows 11 tizimidagi Device Guard siyosati imzolanmagan `dartvm.exe` va `gen_snapshot.exe` fayllarini bloklaydi (`exit 4551`).
   - Apple qoidasiga ko‘ra iPhone (`.ipa`) ilovasi Windows’da yig‘ilmaydi (macOS + Xcode talab qilinadi). Shu sababli iPhone uchun to‘liq [ios/](file:///D:/Phone%20Link/ios/Runner/Info.plist) Xcode Runner va [build_ios.yml](file:///D:/Phone%20Link/.github/workflows/build_ios.yml) workflow tayyorlandi.
   - Android uchun yakuniy [EnglishLearningApp.apk](file:///D:/Phone%20Link/release/EnglishLearningApp.apk) fayli **imzolangan Microsoft OpenJDK 17 + Google Android SDK 34 + Gradle 8.6 (Native Kotlin)** orqali yig‘ildi.

2. **Imzolash kaliti (Debug/Test signing):**
   - Hozirgi APK Android build `signingConfigs.debug` kaliti bilan imzolangan (`apksigner verify` tasdiqlangan). Google Play Store ga chiqarishdan oldin o‘zingizning release keystore kalitingiz bilan qayta imzolashingiz kerak bo‘ladi.

3. **Jonli Android qurilmada UI sinovi:**
   - `adb devices` bo‘sh bo‘lgani uchun APK kompyuterga ulangan telefon yoki emulyatorda ishga tushirib ko‘rilmadi; uni telefoningizga ko‘chirib o‘rnatishingiz mumkin.

4. **Onlayn AI Tutor va Qurilma STT:**
   - Asosiy AI Tutor oflayn ishlaydi; onlayn LLM javoblari uchun ilova ichidan API kalit kiritish kerak.
   - Speech-to-Text (`SpeechRecognizer`) faqat qurilmada nutqni tanish xizmati mavjud bo‘lgandagina ishlaydi; soxta talaffuz balli berilmaydi.

5. **CEFR Baholash maqomi:**
   - Placement va Level testlari faqat ilova ichidagi taxminiy o‘quv ko‘rsatkichidir; rasmiy CEFR sertifikati emas.
