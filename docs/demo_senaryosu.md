# Demo Senaryosu — Dijital Kira Asistanı

Sunumda uygulamanın ana akışını göstermek için adım adım plan:
**ev sahibi → kiracı → imza → PDF → ödeme**. Toplam süre yaklaşık 10–12 dakika.

## Hazırlık (sunumdan önce)

1. Demo verisinin yerinde olduğunu kontrol edin (gerekirse yeniden yükleyin):
   ```
   python tool/demo_data/seed_demo_data.py
   ```
2. Uygulamayı **gerçek Firebase** ile açın (demo modu değil):
   - Android telefon/emülatör: `flutter run` veya release APK
   - Chrome: `flutter run -d chrome --web-port 8080`
3. İki cihaz/pencere hazırlayın: biri **ev sahibi**, biri **kiracı** olarak giriş yapmış.
   Tek cihaz varsa çıkış yapıp diğer hesapla girin.
4. PDF'in ilk açılışında Roboto yazı tipi internetten indirilir; internet bağlantısı olsun
   (bir kez önceden PDF açarsanız önbelleğe alınır).

### Demo hesapları (yalnızca sunum içindir)

Giriş ekranının altındaki **"Sunum hesapları"** kartında bu iki hesap hazır durur:
hesaba dokunun, e-posta ve şifre dolar, "Giriş Yap"a basın.

| Rol | Ad | E-posta | Şifre |
|---|---|---|---|
| Ev sahibi | Selin Arslan | `demo.evsahibi@example.com` | `Demo2026!` |
| Kiracı | Can Öztürk | `demo.kiraci@example.com` | `Demo2026!` |

### Demo verisi

| Sözleşme | Durum | Ne için |
|---|---|---|
| Moda Cad. No: 12, Kadıköy | **Aktif** (iki imzalı) | PDF, ödemeler, hesaplayıcı |
| Bağdat Cad. No: 200, Maltepe | **İmza bekliyor** | Canlı imza ve itiraz |
| Cemal Gürsel Cad. No: 210, Karşıyaka | **Taslak** | Sihirbaz ve düzenleme |

Aktif sözleşmenin ödemeleri: Eylül **ödendi**, Ekim **eksik ödeme** (20.000 ₺ geldi,
2.500 ₺ kaldı), Kasım dekontu **onay bekliyor**, Aralık ve sonrası **ödenmedi**.

---

## 1. Giriş ve konumlandırma (1 dk)

- "Kira sözleşmesini ve sözleşme sonrası kira dönemini uçtan uca dijitale taşıyan bir
  asistan. e-Devlet tescilinin yerine geçmez; imza, ödeme takibi, hatırlatma ve zam
  hesabı gibi operasyonel işleri çözer."
- Kayıt ekranını gösterin: TC kimlik doğrulaması, rol kayıttan sonra seçilir, bir kişi hem
  ev sahibi hem kiracı olabilir.

## 2. Ev sahibi: sözleşme sihirbazı (2 dk) — Selin

1. Ana ekran: sözleşmeler durum etiketleriyle (Taslak / İmza Bekliyor / Aktif).
2. **Taslak** karta dokunun → 7 adımlı sihirbaz.
3. Ödeme adımında depozitoyu 3 aylık kiradan fazla yazın → **TBK uyarısı**, ilerlenemez.
   Düzeltin.
4. Özel şartlar: hazır seçenekler + serbest metin.
5. "Taslak olarak kaydet" ile çıkın (göndermeyin; taslak demo için kalsın).

## 3. Kiracı: inceleme, itiraz ve imza (3 dk) — Can

1. Kiracının listesinde taslak **görünmez**; yalnızca kendisine gönderilenler görünür.
2. **Bağdat Cad.** sözleşmesini açın: tüm maddeler, demirbaşlar, özel şartlar, TC maskeli.
3. Seçenek A — **İtiraz**: "İtiraz Et" → not yazın → sözleşme ev sahibine döner;
   Selin'de kartta ve sihirbazda not görünür, düzeltip yeniden gönderir.
4. Seçenek B — **İmza**: "İmzala" → parmakla imza → "Önce kiracı, sonra ev sahibi
   imzalar; kiracı imzaladıktan sonra hiçbir madde değiştirilemez."
5. Selin "İmzala ve Onayla" → sözleşme **aktif** ve kilitli.

## 4. PDF (1 dk)

- Aktif sözleşmede sağ üstteki PDF ikonu → Türkçe karakterli kira sözleşmesi:
  taraflar (PDF'te TC tam), maddeler, TBK genel şartları, iki imza ve imza tarihleri.
- Yazdırma ve paylaşma butonları.

## 5. Kira ödemeleri (3 dk) — Moda Cad. sözleşmesi

1. **Can** (kiracı) → Ödemeleri Aç:
   - Ekim: "Kalan 2.500 ₺'yi Tamamla" → tamamlama dekontu yükler.
   - Aralık: "Dekont Yükle" → **"Ne kadar ödüyorsunuz?"** — yalnızca kiranın katları
     (1–6 ay, kısmi ödeme yok) → 2 aylık seçip fotoğraf/PDF yükler.
2. **Selin** (ev sahibi) → Ödemeleri Aç:
   - Kasım dekontunu açar: **Onayla / Eksik Ödeme / Reddet** (neden zorunlu).
   - Elden alınan kira için "Elden Alındı".
3. "Dekont ile kapsadığı aylar her zaman aynı işlemde yazılır; Firestore güvenlik
   kuralları bunu sunucuda zorunlu kılar."

## 6. Hatırlatmalar ve zam hesaplayıcı (1 dk)

- Kiracı sözleşme detayında **15 gün kuralı** notu (TBK m. 347).
- Bitişe 30 gün kala ana ekranda hatırlatma kartı; Android'de yerel bildirim.
- **Kira Artışını Hesapla**: kira ve sonraki artış tarihi dolu gelir; TÜFE oranını girin,
  sonuç yazdıkça hesaplanır; istenen oran TÜFE'yi aşarsa yasal sınır uyarısı (TBK m. 344).

## 7. Tahliye taahhütnamesi (isteğe bağlı, 1 dk)

Gerçek veride sözleşme yeni aktif olduğu için **30 gün kuralı** gereği talep butonu
pasiftir ve tarihi yazar — bunu gösterin. Akışın tamamını göstermek isterseniz demo
modunu kullanın (`--dart-define=USE_MOCK=true`, Ahmet → Mehmet sözleşmesi):
ev sahibi imzalayıp talep eder → kiracı imzalar veya itiraz eder → PDF.

## 8. Kapanış (30 sn)

- Güvenlik: kurallar Firebase Emulator'de 112 testle, uygulama 182 testle doğrulandı.
- Bilinen sınır ve sonraki adım: e-posta doğrulaması (bkz. `docs/guvenlik_kontrolu.md`).

## Sorun çıkarsa

| Durum | Çözüm |
|---|---|
| Demo verisi bozuldu | Firebase Console'dan `contracts/demo_*` belgelerini silip betiği yeniden çalıştırın |
| PDF açılmıyor | İnternet bağlantısını kontrol edin (yazı tipi indirilir) |
| Gerçek Firebase'e erişilemiyor | Demo moduna geçin: `--dart-define=USE_MOCK=true` (şifre `Kira123!`) |
