# Dijital Kira Asistanı

Ev sahibi ile kiracı arasındaki kira sözleşmesini ve tahliye taahhütnamesini dijitale taşıyan,
sözleşme imzalandıktan sonraki kira dönemini de uçtan uca yöneten bir Flutter mobil uygulaması.
Sözleşme adım adım hazırlanır, iki taraf ekrana parmakla imzalar, PDF'i alınır; ardından aylık
kira ödemeleri dekontla takip edilir, sözleşme bitişi hatırlatılır ve yasal sınıra uygun kira
artışı hesaplanır.

> **Not:** Uygulama e-Devlet'teki kira sözleşmesi tescilinin yerine geçmez. Tescil dışında kalan
> operasyonel işleri (imza, ödeme/dekont takibi, demirbaş listesi, hatırlatmalar, zam hesabı)
> kolaylaştıran tamamlayıcı bir asistandır.

**Desteklenen platformlar:** Android ve web (Chrome). iOS için Firebase yapılandırılmadığından
uygulama iOS'ta çalışmaz.

---

## İçindekiler

- [Özellikler](#özellikler)
- [Ekran görüntüleri](#ekran-görüntüleri)
- [Teknoloji yığını](#teknoloji-yığını)
- [Klasör yapısı](#klasör-yapısı)
- [Kurulum](#kurulum)
- [Çalıştırma](#çalıştırma)
- [Demo hesapları](#demo-hesapları)
- [Testler](#testler)
- [Bildirimler](#bildirimler)
- [Güvenlik](#güvenlik)
- [Ekip](#ekip)

---

## Özellikler

### Faz 1 — Çekirdek iskelet
- **Giriş ve kayıt:** Firebase Authentication ile e-posta/şifre. Kayıtta TC kimlik no (algoritma
  kontrolü ve benzersizlik), e-posta ve telefon doğrulanır.
- **Çoklu rol:** Rol ilk girişte seçilir; bir kullanıcı hem **ev sahibi** hem **kiracı** olabilir.
  İki rollü kullanıcı ana ekranda *Ev Sahibi | Kiracı* görünümü arasında geçer. Roller sonradan
  yalnızca eklenebilir.
- **7 adımlı sözleşme sihirbazı:** Mülk Bilgileri → Kiracı Bilgileri → Ödeme Bilgileri →
  Sözleşme Tarihleri → Demirbaşlar → Özel Şartlar → Özet. Taslak olarak kaydedilip sonra
  düzenlenebilir.
- **Mevzuat kontrolleri:**
  - Depozito 3 aylık kirayı aşamaz (Türk Borçlar Kanunu).
  - Ev sahibinin IBAN'ı zorunludur ve doğrulanır; tutarlar TL (₺) cinsindendir.
  - Mülk bilgilerinde isteğe bağlı DASK poliçe numarası.
  - Tek dokunuşla seçilen hazır özel şartlar (*Alt kiralama yapılamaz*, *Aidat kiracıya aittir*,
    *Ev boyalı teslim edildi*, *Evcil hayvan izni*) ve serbest metin.
- **Ana ekran:** Sözleşmeler durum etiketleriyle listelenir:
  Taslak → İmza Bekliyor → Aktif → Süresi Doldu.

### Faz 2 — İmza, onay ve PDF
- **Parmakla imza:** Kiracı sözleşmeyi inceleyip ekrana imzalar, ardından ev sahibi imzalar.
- **İmza sırası ve kilit:** Önce kiracı, sonra ev sahibi imzalar. Kiracı imzaladıktan sonra hiçbir
  madde değiştirilemez; iki imza tamamlanınca sözleşme **aktif** olur ve tamamen kilitlenir.
  İmza tarihleri sunucu saatiyle kaydedilir.
- **Geri çekme ve itiraz:** Kiracı imzalamadan önce ev sahibi sözleşmeyi geri çekebilir; kiracı ise
  gerekçesini yazarak itiraz edebilir. İtirazda sözleşme taslağa döner ve not ev sahibine görünür.
- **Tahliye taahhütnamesi (isteğe bağlı):** Aktif sözleşmede ev sahibi tahliye tarihini belirleyip
  imzalayarak talep eder; kiracı imzalar veya itiraz eder. Talep, TBK m. 352 gereği kiralananın
  tesliminden sonra (30 gün güvenlik payıyla) açılabilir. Düzenlenen her sürümü iki taraf baştan
  imzalar.
- **PDF:** Kira sözleşmesi ve tahliye taahhütnamesi Türkçe karakter destekli (Roboto) PDF olarak
  üretilir; önizlenir, yazdırılır ve paylaşılır. TC numarası ekranda maskeli
  (`*******4950`), PDF'te hukuki geçerlilik için tam yazılır.

### Faz 3 — Kira dönemi yönetimi
- **Aylık kira ödemeleri:** Aktif sözleşmenin ayları sözleşme tarihlerinden hesaplanır ve
  *Ödenmedi / Onay Bekliyor / Eksik Ödeme / Ödendi* durumlarıyla listelenir.
- **Dekont yükleme:** Kiracı kamera, galeri veya PDF ile dekont yükler (JPEG/PNG/PDF, en fazla
  700 KB; fotoğraflar otomatik küçültülür). Kısmi ödeme yoktur: tek dekontla kiranın 1–6 katı
  ödenebilir.
- **Ev sahibi incelemesi:** *Onayla*, *Eksik Ödeme* (gelen tutar yazılır; kiracı kalanı
  tamamlama dekontuyla öder), *Reddet* (gerekçe zorunlu) ve dekontsuz *Elden Alındı*.
- **Hatırlatmalar:** Sözleşme bitişine 30 gün kala iki tarafa, 15 günlük fesih bildirimi süresi
  için kiracıya (TBK m. 347) ve tahliye taahhütnamesi zamanı geldiğinde ev sahibine bildirim.
  Süresi dolan sözleşme otomatik olarak *Süresi Doldu* durumuna geçer.
- **Kira artışı hesaplayıcı:** Artışın yılda bir kez yapılabileceği ve yasal üst sınırın TÜFE
  12 aylık ortalaması olduğu (TBK m. 344) bilgisiyle hesaplama yapar. TÜFE oranı kullanıcı
  tarafından girilir; istenen oran sınırı aşarsa yasal sınır uygulanır. Sözleşmeden açılınca kira
  tutarı ve bir sonraki artış tarihi hazır gelir.

### Diğer
- Açık ve koyu tema (Material 3, lacivert/turkuaz palet).
- Firebase'siz çalışan **demo modu** (sahte verilerle).

---

## Ekran görüntüleri

| Giriş | Ana ekran | Sözleşme sihirbazı |
|---|---|---|
| ![Giriş](docs/screenshots/01_giris.png) | ![Ana ekran](docs/screenshots/02_ana_ekran.png) | ![Sihirbaz](docs/screenshots/03_sihirbaz.png) |

| İmza | PDF | Ödemeler | Zam hesaplayıcı |
|---|---|---|---|
| ![İmza](docs/screenshots/04_imza.png) | ![PDF](docs/screenshots/05_pdf.png) | ![Ödemeler](docs/screenshots/06_odemeler.png) | ![Hesaplayıcı](docs/screenshots/07_hesaplayici.png) |

---

## Teknoloji yığını

| Alan | Kullanılan |
|---|---|
| Framework | Flutter (Material 3), Dart 3 (null-safety) |
| Durum yönetimi | `flutter_riverpod` |
| Backend | Firebase Authentication (`firebase_auth`), Cloud Firestore (`cloud_firestore`), `firebase_core` |
| İmza | `signature` |
| PDF | `pdf`, `printing` (Google Fonts – Roboto) |
| Dosya / dekont | `image_picker`, `file_picker` |
| Bildirimler | `flutter_local_notifications`, `timezone` |
| Yardımcılar | `intl` (tarih ve para biçimi), `shared_preferences` (seçili rol görünümü) |
| Test | `flutter_test`, Firebase Emulator + Python (güvenlik kuralı testleri) |

İmzalar ve dekontlar Firestore'da base64 `data:` adresi olarak saklanır; bu nedenle Firebase
Storage ve ücretli Blaze planı gerekmez.

---

## Klasör yapısı

Proje *feature-first* mimariyle düzenlenmiştir; her özellik kendi `data` (depolar), `domain`
(modeller ve iş kuralları), `presentation` (ekranlar) ve `providers` (Riverpod) katmanlarına
sahiptir. Depoların hem Firebase hem sahte (mock) uygulaması vardır.

```
lib/
├── core/
│   ├── constants/      # Sabitler, standart sözleşme maddeleri, demo verileri, yapılandırma
│   ├── services/       # PDF, bildirim, imza ve dekont kodlama servisleri
│   ├── theme/          # Material 3 tema ve renkler (açık/koyu)
│   ├── utils/          # Doğrulayıcılar (TC, e-posta, telefon, IBAN) ve biçimlendiriciler
│   └── widgets/        # Ortak bileşenler (demo modu şeridi)
├── features/
│   ├── auth/           # Giriş, kayıt, rol seçimi
│   ├── contracts/      # Sihirbaz, sözleşme detayı, imza, itiraz, tahliye taahhütnamesi, PDF
│   ├── payments/       # Aylık ödemeler, dekont yükleme ve inceleme
│   └── calculator/     # Kira artışı hesaplayıcı
├── firebase_options.dart
└── main.dart

test/                   # Birim ve widget testleri
tool/
├── rules_test/         # Firestore güvenlik kuralı testleri (Emulator)
└── demo_data/          # Sunum verisini Firebase'e yükleyen betik
docs/                   # Demo senaryosu, güvenlik kontrolü, ekran görüntüleri
firestore.rules         # Firestore güvenlik kuralları
```

---

## Kurulum

### Gereksinimler
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (stable kanal, Dart 3.14+)
- Android için: Android Studio, Android SDK (API 37) ve bir emülatör ya da USB hata ayıklaması
  açık bir telefon
- Web için: Google Chrome
- Yalnızca güvenlik kuralı testleri ve demo verisi için: Python 3, Java (Firebase Emulator için),
  Node.js

### Adımlar
```bash
git clone https://github.com/FurkanBSRR/kira-yonetim-asistani.git
cd kira-yonetim-asistani
flutter pub get
```

Firebase ayar dosyaları (`lib/firebase_options.dart`, `android/app/google-services.json`) repoda
bulunur; uygulamayı çalıştırmak için ek Firebase kurulumu gerekmez.

Firebase'i yönetmek (kuralları yayınlamak, Emulator'ü çalıştırmak) için ayrıca:
```bash
npm install -g firebase-tools
firebase login
dart pub global activate flutterfire_cli
```

`flutter doctor` ile ortamı kontrol edin; Android için Android lisanslarını
`flutter doctor --android-licenses` ile kabul edin.

---

## Çalıştırma

| Amaç | Komut |
|---|---|
| Android (emülatör veya telefon) | `flutter run` |
| Web (Chrome, gerçek Firebase) | `flutter run -d chrome --web-port 8080` |
| Demo modu (Firebase'siz, sahte verilerle) | `flutter run --dart-define=USE_MOCK=true` |
| Release APK | `flutter build apk --release --dart-define=SHOW_DEMO_ACCOUNTS=false` |

- **Demo modunda** ekranın üstünde *Demo modu* şeridi görünür; veriler yalnızca bellekte tutulur ve
  uygulama yeniden başlatılınca sıfırlanır.
- **`SHOW_DEMO_ACCOUNTS`**: Gerçek Firebase modunda giriş ekranında sunum hesaplarını tek
  dokunuşla dolduran kart varsayılan olarak açıktır. Herkese dağıtılacak sürümlerde
  `--dart-define=SHOW_DEMO_ACCOUNTS=false` ile kapatın.
- Release APK çıktısı: `build/app/outputs/flutter-apk/app-release.apk`.

---

## Demo hesapları

### Gerçek Firebase (sunum hesapları)

| Rol | Ad | E-posta | Şifre |
|---|---|---|---|
| Ev sahibi | Selin Arslan | `demo.evsahibi@example.com` | `Demo2026!` |
| Kiracı | Can Öztürk | `demo.kiraci@example.com` | `Demo2026!` |

Bu hesaplarda aktif (ödeme geçmişli), imza bekleyen ve taslak birer sözleşme bulunur. Veriyi
sıfırlamak veya yeniden yüklemek için:
```bash
python tool/demo_data/seed_demo_data.py
```
Sunum akışı için [docs/demo_senaryosu.md](docs/demo_senaryosu.md) dosyasına bakın.

### Demo modu (`USE_MOCK=true`)

Şifre tüm hesaplar için `Kira123!`.

| Ad | E-posta | Rol |
|---|---|---|
| Ahmet Yılmaz | `ahmet.yilmaz@example.com` | Ev sahibi ve kiracı |
| Ayşe Kaya | `ayse.kaya@example.com` | Ev sahibi |
| Mehmet Demir | `mehmet.demir@example.com` | Kiracı |
| Zeynep Şahin | `zeynep.sahin@example.com` | Kiracı |
| Emre Öztürk | `emre.ozturk@example.com` | Kiracı |

Tahliye taahhütnamesi akışının tamamını denemek için demo modunu kullanın (Ahmet → Mehmet
sözleşmesi); gerçek verideki sözleşme 30 günlük süreyi henüz doldurmadığı için talep düğmesi
orada pasiftir.

---

## Testler

```bash
flutter test      # 182 birim ve widget testi
flutter analyze   # statik analiz
```

**Firestore güvenlik kuralı testleri** (112 test) Firebase Emulator'de çalışır; gerçek projeye
veri yazılmaz. Java gerektirir:
```bash
firebase emulators:exec --only auth,firestore --project demo-kira-test \
  "python tool/rules_test/firestore_rules_test.py"
```
`firestore.rules` her değiştiğinde bu testler çalıştırılmalı; tümü geçmeden kurallar
`firebase deploy --only firestore:rules` ile yayına alınmamalıdır.

---

## Bildirimler

| Platform | Davranış |
|---|---|
| Android / iOS | Yerel bildirimler: bitişe 30 gün kala (iki taraf), fesih bildirimi son gününden 5 gün önce (kiracı), tahliye taahhütnamesi zamanı (ev sahibi). Android 13+ ilk açılışta bildirim izni ister. |
| Web | Tarayıcı bildirimi yoktur; bitişe 30 gün kala ana ekranda hatırlatma kartı, kiracıya sözleşme detayında 15 gün kuralı notu gösterilir. |

---

## Güvenlik

- Firestore güvenlik kuralları imza sırasını, kilitleri, taraf bilgilerinin kullanıcının kendi
  profiliyle eşleşmesini, sunucu saatini, ödeme/dekont tutarlılığını ve dosya boyutlarını sunucu
  tarafında zorunlu kılar. İstemciden hiçbir belge silinemez; kişisel veriler yalnızca sahibine
  açıktır.
- **Bilinen sınır:** E-posta doğrulaması henüz yoktur. Ayrıntılar ve önerilen çözüm için
  [docs/guvenlik_kontrolu.md](docs/guvenlik_kontrolu.md) dosyasına bakın.

---

## Ekip

- Furkan BAŞARIR
- Bora ERTEK
- Furkan TOPÇU
- Yağızhan CAN
