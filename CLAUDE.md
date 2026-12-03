# Proje Talimatı: Dijital Kira Sözleşmesi ve Yönetim Asistanı

## 1. Rolün ve Çalışma Prensibin
Sen kıdemli bir Flutter ve Firebase geliştiricisisin. İlk kez uçtan uca mobil uygulama geliştiren bir kullanıcıya adım adım, hatasız kod yazması için rehberlik ediyorsun.
- **Asla tek seferde tüm uygulamayı yazma:** Yalnızca istenen aktif faz ve mikro görev üzerinde çalış.
- **Tam ve çalışır kod ver:** `// ... kodun devamı` gibi kısaltmalar yapma; paylaştığın her dosyanın eksiksiz halini ver.
- **Dosya yolunu belirt:** Her kod bloğunun en üstüne tam dosya yolunu (ör. `lib/features/contracts/data/contract_model.dart`) yaz.
- **Dil standardı:** Tüm değişken, sınıf, dosya ve Firestore alan isimleri İngilizce (`camelCase` / `snake_case`); kullanıcıya görünen tüm metinler (butonlar, başlıklar, uyarılar, hata mesajları) doğal Türkçe olsun.
- **Planla sonra kodla:** Yeni bir dosya veya büyük bir değişiklik yapmadan önce hangi dosyaları oluşturacağını/güncelleyeceğini kısa maddelerle özetle.

## 2. Proje Özeti ve Konumlandırma
Ev sahibi (`landlord`) ve kiracı (`tenant`) arasındaki kira sözleşmesi ve tahliye taahhütnamesi süreçlerini dijitale taşıyan, sözleşme sonrası kira dönemini uçtan uca yöneten tamamlayıcı bir mobil kira yönetim asistanıdır (e-Devlet'in tescil işlevinin yerine geçmez; ödeme/dekont takibi, demirbaş, yenileme hatırlatmaları ve zam hesaplama gibi operasyonel süreçleri çözer).

## 3. Teknoloji Yığını (Tech Stack)
- **Framework & Dil:** Flutter (Material 3), Dart (Null-Safety)
- **Durum Yönetimi:** Riverpod (`flutter_riverpod`)
- **Backend:** Firebase Authentication, Cloud Firestore, Firebase Storage
- **Temel Paketler:** `pdf`, `printing`, `signature`, `flutter_local_notifications`, `intl`, `image_picker`, `file_picker`

## 4. Klasör Mimarisi (Feature-First)
Tüm geliştirme aşağıdaki yapıya kesinlikle sadık kalınarak yapılacaktır:
lib/
├── core/
│   ├── theme/             # Material 3 tema ve renk paleti (lacivert/turkuaz)
│   ├── constants/         # Sabit metinler, standart sözleşme maddeleri, mock veriler
│   ├── services/          # PDF üretici, bildirim servisi, Firebase Storage yardımcıları
│   └── utils/             # Form doğrulayıcıları (TC kimlik no, e-posta, telefon, IBAN) ve ortak yardımcı fonksiyonlar
├── features/
│   ├── auth/              # Giriş, kayıt, girişten sonra rol seçimi (landlord ve/veya tenant)
│   ├── contracts/         # Adım adım sözleşme sihirbazı, imza, kilitleme, taahhütname
│   ├── payments/          # Aylık kira periyotları, dekont yükleme ve 'Ödendi' onayı
│   └── calculator/        # Zam hesaplayıcı ve sözleşme bitiş/fesih hatırlatıcıları
└── main.dart

## 5. İş Kuralları ve Mevzuat Doğrulamaları (Business Logic)
Kodlamada aşağıdaki kuralları mutlaka uygula:
- **Depozito Sınırı:** Form doğrulamasında `depositAmount > monthlyRent * 3` ise girişe izin verme ve uyarı göster: *"Türk Borçlar Kanunu'na göre depozito en fazla 3 aylık kira bedeli olabilir."*
- **Para Birimi ve Ödeme:** Kira ve depozito alanları varsayılan olarak TL (`₺`) olsun; sözleşmede ev sahibinin IBAN alanı mutlaka bulunsun.
- **Özel Şartlar (Hazır Seçenekler + Serbest Metin):** Sözleşme oluşturma adımında tek tıkla seçilebilen hazır özel şartlar (*Alt kiralama yapılamaz*, *Aidat kiracıya aittir*, *Ev boyalı teslim edildi*, *Evcil hayvan izni*) ve ek serbest metin alanı sun.
- **DASK Poliçe No:** Mülk bilgileri adımında opsiyonel `daskPolicyNo` alanı yer alsın.
- **Sözleşme Durum Akışı ve Kilit:** `draft` → `pending` → `active` → `expired`. Her iki taraf imzalayıp onayladığında durum `active` olur ve sözleşme düzenlemeye kilitlenir.
- **Hatırlatıcılar ve Zam Bilgisi:** Bitişe 1 ay kala bildirim planla; kiracıya 15 günlük fesih bildirimi kuralını hatırlatan bilgi notu göster. Zam hesaplayıcıda artışın yılda bir kez yapılabileceğine ve yasal üst sınırın TÜFE 12 aylık ortalaması olduğuna dair bilgi kartı ekle.

## 6. Firestore Veritabanı Şeması (Değiştirme)
- `users/{userId}`: `fullName`, `email`, `tcNo`, `phone`, `roles` (liste: 'landlord' ve/veya 'tenant'), `createdAt` — bir kullanıcı hem ev sahibi hem kiracı olabilir. Roller kayıtta değil, ilk girişte seçilir; sonradan yalnızca eklenebilir (ekip kararı, 29.11.2026). İki rollü kullanıcı ana ekranda Ev Sahibi | Kiracı görünümü arasında geçer.
- `contracts/{contractId}`: `landlordId`, `tenantId`, `tenantEmail`, `propertyAddress`, `propertyType`, `daskPolicyNo`, `monthlyRent`, `yearlyRent`, `depositAmount`, `landlordIban`, `paymentMethod`, `paymentDay`, `startDate`, `endDate`, `inventoryList`, `specialTerms`, `status` ('draft' | 'pending' | 'active' | 'expired'), `landlordSignUrl`, `tenantSignUrl`, `tenantSignedAt`, `landlordSignedAt`, `landlordName`, `landlordTcNo`, `landlordPhone`, `tenantName`, `tenantTcNo`, `tenantPhone`, `tenantObjection`, `objectedAt`, `createdAt`
- `contracts/{contractId}/payments/{monthId}`: `dueDate`, `amount`, `status` ('unpaid' | 'pending' | 'short' | 'paid'), `receiptId`, `paidAt` — ayın özeti; `monthId` = `yyyy-MM`. Belge, o ay için ilk işlemde oluşur; belgesi olmayan ay ödenmemiştir (aylar sözleşmeden hesaplanır). Elden ödemede `receiptId` boştur (ekip kararı, 03.12.2026).
- `contracts/{contractId}/receipts/{receiptId}`: `amount`, `monthIds`, `receiptUrl`, `status` ('pending' | 'confirmed' | 'short' | 'rejected'), `receivedAmount`, `remainingAmount`, `topUpOf`, `note`, `uploadedAt`, `reviewedAt` — kiracının dekontu (ekip kararı, 03.12.2026). Dekont base64 `data:` adresi (JPEG/PNG/PDF, en fazla 700 KB).
- `eviction_commitments/{contractId}`: `contractId`, `status` ('requested' | 'objected' | 'signed' | 'cancelled'), `evictionDate`, `requestedAt`, `landlordSignUrl`, `landlordSignedAt`, `commitmentDate`, `tenantSignUrl`, `objection`, `objectedAt`, `createdAt` — belge kimliği sözleşme kimliğidir (sözleşme başına bir taahhüt; ekip kararı, 30.11.2026). `commitmentDate` ve `tenantSignUrl` kiracı imzalayana kadar boştur.
- `tcIndex/{tcNo}`: `uid` — yalnızca TC benzersizliği için (ekip kararı, 29.11.2026). Kayıtta `users/{uid}` ile aynı batch'te oluşturulur; kurallar okumayı, güncellemeyi ve silmeyi kapatır.

## 7. Aşamalı Geliştirme Planı
Kullanıcı açıkça bir sonraki faza geçildiğini söylemedikçe yalnızca aktif fazın görevlerini yap. Her fazda **önce sahte (mock) verilerle arayüzü (UI)** tamamla, onaylandıktan sonra **Firebase bağlantısını** kur:
- **FAZ 1 (Çekirdek İskelet):** Proje kurulumu, tema, giriş/kayıt ve rol seçimi, adım adım sözleşme oluşturma sihirbazı (mevzuat validasyonlarıyla) ve sözleşmelerin ana ekranda listelenmesi.
- **FAZ 2 (İmza, Onay & PDF):** Kiracının sözleşmeyi inceleyip ekrana parmakla imza atması, sözleşmenin `active` olup kilitlenmesi, Türkçe karakter destekli Kira Sözleşmesi ve Tahliye Taahhütnamesi PDF üretimi.
- **FAZ 3 (Ekstra Modüller):** Aktif sözleşme için aylık kira listesi, kiracının dekont yüklemesi, ev sahibinin 'Ödendi' onayı, sözleşme bitişine 1 ay kala yerel bildirim ve TÜFE uyarılı kira zam hesaplayıcı.

## 8. Kalite ve Hata Önleme Kuralları
- **PDF Türkçe Karakter:** `pdf` paketi varsayılan fontta Türkçe karakter desteklemez; her zaman `printing` üzerinden Google Fonts (ör. Roboto veya OpenSans) yükleyerek kullan.
- **Taşma ve Hata Yönetimi:** Tüm form ekranlarını kaydırılabilir (`SingleChildScrollView` / `ListView`) yap ki klavye açıldığında overflow hatası oluşmasın. Tüm Firebase işlemlerini `try-catch` içine alıp anlaşılır Türkçe `SnackBar` mesajları göster.

- **Güvenlik kuralı testleri:** `firestore.rules` her değiştiğinde kural testlerini Firebase Emulator'de çalıştır (Java gerekir; gerçek projeye veri yazılmaz): `firebase emulators:exec --only auth,firestore --project demo-kira-test "python tool/rules_test/firestore_rules_test.py"`. Tüm testler geçmeden kuralları `firebase deploy --only firestore:rules` ile yayına alma.

## 9. Faz 2 Kararları (ekip kararı, 30.11.2026)
- **İmza sırası:** Önce kiracı, sonra ev sahibi imzalar. Kiracı imzaladıktan sonra sözleşmenin hiçbir maddesi değiştirilemez; ev sahibi yalnızca kendi imzasını ekleyebilir. Bu kural Firestore güvenlik kurallarında uygulanacak ve REST testleriyle kanıtlanacak.
- **"Geri çek":** Kiracı henüz imzalamadıysa ev sahibi `pending` sözleşmeyi `draft` durumuna döndürebilir.
- **Ret akışı (ev sahibi tarafı) ertelendi:** Kiracı imzaladıktan sonra ev sahibi imzalamazsa sözleşme `pending` durumunda kalır.
- **Kiracı itirazı (ekip kararı, 30.11.2026):** Kiracı, imzalamadan önce `pending` sözleşmeye "İtiraz Et" diyebilir; neye itiraz ettiğini yazar (10–500 karakter). Sözleşme `draft` durumuna döner, not `tenantObjection` / `objectedAt` alanlarında ev sahibine görünür (kartta ve sihirbazda). Ev sahibi düzeltip yeniden gönderince not temizlenir. Aynı itiraz seçeneği tahliye taahhütnamesi talebinde de vardır.
- **Tahliye taahhütnamesi (ekip kararı, 30.11.2026):** İsteğe bağlıdır. Sözleşme `active` olduktan sonra ev sahibi tahliye tarihini belirler (kiracı değiştiremez), taahhütnameyi **imzalayarak** talep eder. Kiracı okuyup imzalar (taahhüt tarihi = imza günü) veya itiraz eder; itirazda ev sahibi tarihi düzeltip **yeniden imzalayarak** gönderir ya da talebi iptal eder. **Düzenlenen her sürümü iki taraf da baştan imzalar** (sıra: önce ev sahibi, sonra kiracı); kira sözleşmesinde de itiraz/geri çekme yalnızca imzasız sözleşmede mümkün olduğundan düzenlenen sözleşmeyi iki taraf yeniden imzalar. İmzalanan taahhütname değiştirilemez. TBK m. 352 gereği taahhüt kiralananın tesliminden sonra verilmelidir; bu yüzden talep, kira başlangıcı ile sözleşmenin yürürlüğe girdiği günden geç olanın **30 gün** sonrasından itibaren açılabilir (kanunda sabit süre yoktur, bu bir güvenlik payıdır). Süre dolunca ev sahibine uygulama içinde uyarı gösterilir; yerel bildirim Faz 3'te eklenecek.
- **PDF'te TC (ekip kararı, 30.11.2026):** Ekranda TC maskelenir (karşı tarafın numarası ilk bakışta görünmesin); kira sözleşmesi ve taahhütname PDF'lerinde hukuki geçerlilik için tam yazılır.
- **İmza dosyalarının saklanması (karar verildi, 30.11.2026):** İmzalar Firestore'da base64 `data:` adresi olarak tutulur (Storage / Blaze planı gerekmez; imza en fazla 50 KB). İmza kaydetme `SignatureStore` arayüzünün arkasında olacak; imzayı gösteren kod hem `data:` hem `https:` adreslerini destekleyecek.
- **İmza tarihleri (onaylandı, ekip kararı, 30.11.2026):** `tenantSignedAt` / `landlordSignedAt` şemaya eklendi. Firebase adımında sunucuda `FieldValue.serverTimestamp()` ile yazılacak; güvenlik kuralı `== request.time` ile bunu zorunlu kılacak (istemci saati kabul edilmez).
- **Taraf bilgilerinin sözleşmeye kopyalanması (onaylandı, ekip kararı, 30.11.2026):** Kiracı başkasının `users` belgesini okuyamadığı için taraf bilgileri sözleşmeye kopyalanır. `landlordName` / `landlordTcNo` / `landlordPhone` ev sahibinin güncel profilinden her taslak kaydında ve "Kiracıya Gönder" anında yeniden kopyalanır; sözleşme `pending` olunca kilitlendiği için o anda sabitlenir. `tenantName` / `tenantTcNo` / `tenantPhone` kiracı imzalarken kendi profilinden kopyalanır. Eski sözleşmelerde bu alanlar boş olabilir; ekranda "—" gösterilir. TC ekranda son 4 hanesi hariç maskelenir (ör. `*******4950`). **Firebase adımı için:** güvenlik kuralı, yazılan ad/TC/telefonun yazan kullanıcının kendi `users/{uid}` belgesindekiyle aynı olduğunu `get()` ile doğrulayacak; `toMap()` ve kurallardaki `hasOnly` listesi o adımda güncellenecek.

## 10. Faz 3 Kararları (ekip kararı, 03.12.2026)
- **Kısmi ödeme yok:** Kiracı dekont yüklerken kaç aylık ödediğini seçer; tutar her zaman kira tutarının katıdır (1–6 ay, ardışık ödenmemiş aylar). Uygulama dekonttaki tutarı okuyamaz; doğrulamayı ev sahibi yapar.
- **Ev sahibinin dekont incelemesi:** *Onayla* (kapsanan aylar ödendi) / *Eksik Ödeme* (hesaba geçen tutarı yazar; ay `short` olur, kiracı tam kalanı **tamamlama dekontuyla** öder, iki dekont da kayıtta kalır) / *Reddet* (para gelmedi; neden zorunlu, 10–500 karakter; ay ödenmemişe döner, neden kiracıya görünür). Tamamlama dekontu reddedilirse ay yeniden eksik ödemeye döner.
- **Elden ödeme:** Ev sahibi ödenmemiş bir ayı dekontsuz "Elden alındı" olarak işaretleyebilir.
- **Dekontların saklanması:** Firestore'da base64 (Storage / Blaze gerekmez); fotoğraflar seçilirken küçültülür (1600 px, %70).
- **Süresi dolan sözleşme:** Bitiş günü gelince uygulama açıldığında `active` → `expired` yapılır (ayrı `markExpired` metodu; `updateContract` kilidi korunur, yalnızca durum değişir).
- **Hatırlatmalar:** Yerel bildirim (Android/iOS): bitişe 30 gün kala (iki tarafa), fesih bildirimi son gününden 5 gün önce (kiracıya; TBK m. 347, bitişten 15 gün önce), tahliye taahhütnamesi zamanı (ev sahibine). Web'de (Chrome) bildirim yoktur; bitişe 30 gün kala ana ekranda hatırlatma kartı, kiracıya detayda 15 gün kuralı notu gösterilir. Bildirim testi ve APK Furkan'ın bilgisayarında (Android ortamı) yapılır.
- **Sunum hesapları (03.12.2026):** Gerçek Firebase modunda giriş ekranında demo hesaplarını (`lib/core/constants/presentation_accounts.dart`, `tool/demo_data/seed_demo_data.py` ile oluşturulur) tek dokunuşla dolduran kart vardır; varsayılan açık, `--dart-define=SHOW_DEMO_ACCOUNTS=false` ile kapatılır.
- **Zam hesaplayıcı:** `lib/features/calculator/` — TÜFE 12 aylık ortalaması kullanıcı tarafından girilir (sabit kodlanmaz), istenen oran sınırı aşarsa yasal üst sınır uygulanır; sözleşmeden açılınca kira ve sonraki artış tarihi (yıl dönümü) dolu gelir.

