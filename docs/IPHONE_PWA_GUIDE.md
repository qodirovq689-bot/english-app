# iPhone uchun EngUz A1–C1 Ilovasini Ishga Tushirish Qo‘llanmasi

## 1. Kompyuterda serverni ishga tushirish
PowerShell yoki terminalda quyidagi buyruqni bajaring:

```powershell
python "D:\Phone Link\scripts\serve_iphone_app.py"
```

Terminalda sizning lokal Wi-Fi IP manzilingiz ko‘rsatiladi, masalan:
`iPhone Safari URL (same Wi-Fi): http://192.168.x.x:8765`

## 2. iPhone’ga ilova sifatida o‘rnatish (Xcode va App Store’siz)
1. iPhone va Windows kompyuter **bir xil Wi-Fi** tarmog‘iga ulangan bo‘lsin (agar Windows Firewall so‘rasa, `8765` port / Python uchun lokal tarmoqqa ruxsat bering).
2. iPhone’da **Safari** brauzerini oching va terminalda chiqqan `http://192.168.x.x:8765` manziliga kiring.
3. Pastki paneldagi **Ulashish (Share)** tugmasini bosing.
4. Ro‘yxatdan **"Add to Home Screen" ("Ekraningizga qo‘shish")** ni tanlab **Add** ni bosing.
5. Endi iPhone asosiy ekranida **EngUz A1-C1** ikonasi paydo bo‘ladi va ilova to‘liq ekran rejimida ochiladi.

## 3. Offline rejim (Internetsiz ishlash)
- Har bir bo‘lim sahifasida **"Offline saqlash"** tugmasi mavjud — bosilganda o‘sha bo‘limdagi barcha 8 ta dars va 16 ta MP3 audio fayllar iPhone xotirasiga (CacheStorage) yuklanadi.
- Ilova qobig‘i (`index.html`, `app.css`, `app.js`, ikonalar) Service Worker (`sw.js`) orqali avtomatik keshlanadi.
