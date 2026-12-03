# Teslim Öncesi — Furkan'ın Görevleri

Selam Furkan! Faz 1, 2 ve 3 bitti ve GitHub'da. Teslim öncesi listede kalan işler:
**README**, **gerçek Android cihazda test**, **release APK** ve en sonda **v1.0 etiketi**.
Bunlar Android ortamı gerektirdiği için senin bilgisayarında yapılacak. Diğer teslim
işleri (koyu tema kontrolü, Firebase demo verisi, güvenlik kuralları kontrolü, demo
senaryosu) yapıldı.

Önce şunları okuman yeterli:
- `CLAUDE.md` — özellikle 9. (Faz 2) ve 10. (Faz 3) bölümlerdeki kararlar
- `docs/demo_senaryosu.md` — demo hesapları ve sunum akışı
- `docs/guvenlik_kontrolu.md` — kuralların son kontrolü ve bilinen sınır

---

## 0. Projeyi güncelle

```
git pull
flutter pub get
flutter test
```
Tüm testler geçmeli (179 test). Geçmeyen olursa Bora'ya yaz.

---

## 1. README.md

Kökteki `README.md` dosyasını Türkçe olarak baştan yaz. Bilgileri `CLAUDE.md`,
`pubspec.yaml`, `firebase.json` ve `lib/` klasöründen al. İçermesi gerekenler:

1. Proje adı ve 2–3 cümlelik tanım (e-Devlet tescilinin yerine geçmediği notu dahil).
2. Özellikler: Faz 1 (giriş/kayıt, çoklu rol, 7 adımlı sihirbaz, mevzuat kontrolleri),
   Faz 2 (parmakla imza, imza sırası, itiraz, isteğe bağlı tahliye taahhütnamesi, PDF),
   Faz 3 (aylık kira ödemeleri ve dekontlar, eksik ödeme/tamamlama, elden ödeme,
   hatırlatmalar/bildirimler, zam hesaplayıcı).
3. Teknoloji yığını (pubspec.yaml'daki paketler).
4. Klasör yapısı (`lib/` altındaki gerçek klasörlere göre kısa ağaç).
5. Kurulum: Flutter SDK, `flutter pub get`, Firebase CLI (`npm install -g firebase-tools`
   + `firebase login`), FlutterFire CLI (`dart pub global activate flutterfire_cli`).
   Firebase ayar dosyaları (`lib/firebase_options.dart`, `android/app/google-services.json`)
   repoda bulunur.
6. Çalıştırma: gerçek Firebase `flutter run -d chrome --web-port 8080`; Firebase'siz demo
   modu `flutter run -d chrome --web-port 8080 --dart-define=USE_MOCK=true`; Android için
   `flutter run`.
7. Demo hesapları: gerçek Firebase'de `docs/demo_senaryosu.md` içindekiler; demo modunda
   `lib/core/constants/mock_data.dart` içindeki 5 kullanıcı (şifre `Kira123!`).
8. Testler: `flutter test`; güvenlik kuralı testleri
   `firebase emulators:exec --only auth,firestore --project demo-kira-test "python tool/rules_test/firestore_rules_test.py"`
   (Java gerekir); demo verisi `python tool/demo_data/seed_demo_data.py`.
9. Bildirimler: Android/iOS'ta yerel bildirim; web'de uygulama içi hatırlatma kartı.
10. Ekran görüntüleri: aşağıdaki 2. adımda telefondan alacağın görüntüleri
    `docs/screenshots/` klasörüne koyup README'de göster (giriş, ana ekran, sihirbaz,
    imza, PDF, ödemeler, hesaplayıcı).
11. Ekip: Bora ve Furkan.

---

## 2. Gerçek Android cihazda test

### Kurulum (bir kez)
1. Android Studio'yu kur → **SDK Manager**'dan Android SDK (API 36) ve
   *Android SDK Command-line Tools*'u yükle.
2. Lisansları kabul et ve ortamı kontrol et:
   ```
   flutter doctor --android-licenses
   flutter doctor
   ```
   "Android toolchain" satırı yeşil olmalı.
3. Telefonda: **Ayarlar → Telefon hakkında → Yapım numarası**'na 7 kez dokun →
   **Geliştirici seçenekleri → USB hata ayıklama** açık. USB ile bağla ve izin ver.
   (Telefon yoksa Android Studio → Device Manager → Pixel, API 34+ emülatör.)
4. `flutter devices` cihazı göstermeli.

### Çalıştır
```
flutter run
```
Uygulama gerçek Firebase'e bağlanır (ayar dosyaları repoda). Paket adı:
`com.example.rental_contract_app`.

### Test listesi (demo hesaplarıyla, `docs/demo_senaryosu.md`)
- [ ] Giriş, kayıt (yeni bir test e-postasıyla), rol seçimi, Ev Sahibi | Kiracı geçişi
- [ ] Sihirbaz: klavye açıkken hiçbir formda taşma (sarı-siyah şerit) yok
- [ ] **Parmakla imza** gerçek dokunmatik ekranda düzgün çiziliyor
- [ ] PDF önizleme, **paylaşma** (WhatsApp/e-posta) ve yazdırma
- [ ] Dekont yükleme: **kamera** (izin istenmeli), **galeri** ve **PDF seç** üçü de çalışıyor
- [ ] Ödemeler: onay / eksik ödeme / ret / elden ödeme akışları
- [ ] **Bildirim izni**: Android 13+ ilk açılışta bildirim izni soruluyor
- [ ] **Zamanlanmış bildirim** (aşağıya bak)
- [ ] **Koyu tema**: telefonu koyu temaya al, tüm ekranlar okunaklı
- [ ] Ekran görüntülerini al (README için)

### Zamanlanmış bildirimi test etme
Bildirimler sözleşme bitişine 30 gün kala saat 10:00'da planlanır. Beklemeden denemek için
cihazın tarihini ileri al:
1. Uygulamayı kiracı (`demo.kiraci@example.com`) olarak bir kez aç (bildirimler planlanır),
   sonra uygulamayı kapat.
2. **Ayarlar → Tarih ve saat → Otomatik kapalı** → tarihi **02.08.2027 10:05** yap
   (aktif demo sözleşmesi 01.09.2027'de bitiyor).
3. Birkaç dakika içinde "Sözleşmenin bitmesine 1 ay kaldı" bildirimi gelmeli
   (Android yaklaşık zamanlı planlar, birkaç dakika kayabilir).
4. **Mutlaka** tarihi otomatiğe geri al (yanlış saat Firebase girişini bozar).

Sorun bulursan ekran görüntüsü ve adımlarıyla Bora'ya yaz; düzeltmeler Claude Code ile
yapılır.

---

## 3. Release APK

```
flutter build apk --release
```
Çıktı: `build/app/outputs/flutter-apk/app-release.apk`. Bu dosyayı telefona kurup
(veya `flutter install`) bir kez daha hızlıca dene ve teslim klasörüne koy.

Giriş ekranında sunum için **"Sunum hesapları"** kartı varsayılan olarak açıktır (demo
hesaplarını tek dokunuşla doldurur). Herkese dağıtılacak bir sürümde kapatmak için:
`flutter build apk --release --dart-define=SHOW_DEMO_ACCOUNTS=false`.

Not: APK şu an Flutter'ın debug anahtarıyla imzalanıyor; teslim ve demo için yeterli.
Play Store'a yüklenecekse ayrı bir imza anahtarı (keystore) gerekir.

---

## 4. Bitirme: commit, push ve v1.0 etiketi

README ve ekran görüntüleri hazır, Android testleri geçtiyse:
```
git add README.md docs/screenshots
git commit -m "Teslim: README ve ekran görüntüleri"
git push
git tag -a v1.0 -m "Dijital Kira Asistanı v1.0"
git push origin v1.0
```
APK dosyasını repoya ekleme (büyük ikili dosya); teslim platformuna ayrıca yükle.
