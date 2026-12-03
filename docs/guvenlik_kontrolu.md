# Güvenlik Kuralları — Son Kontrol (03.12.2026)

`firestore.rules` teslim öncesi baştan sona gözden geçirildi.

## Doğrulama

- **Firebase Emulator:** `tool/rules_test/firestore_rules_test.py` — 112 kural testi,
  hepsi geçiyor (kayıt/TC, kişisel veri, roller, sözleşme oluşturma ve kilit, imza
  sırası, itiraz, geri çekme, tahliye taahhütnamesi, ödemeler ve dekontlar, süresi dolan
  sözleşme, liste sorguları).
- **Canlı proje:** kayıt → sözleşme → iki imza → dekont → onay akışı kurallardan geçerek
  denendi; test verileri silindi. Demo verisi de (`tool/demo_data/seed_demo_data.py`)
  kurallardan geçerek yüklendi.

Kurallar her değiştiğinde:
```
firebase emulators:exec --only auth,firestore --project demo-kira-test "python tool/rules_test/firestore_rules_test.py"
```
Tüm testler geçmeden `firebase deploy --only firestore:rules` yapılmamalı.

## Kontrol listesi

| Konu | Durum |
|---|---|
| Kurallarda tanımlanmayan yollar | Varsayılan olarak reddedilir (genel izin satırı yok) |
| Silme | Hiçbir belge istemciden silinemez |
| Kişisel veri | `users` belgesi yalnızca sahibine açık; `tcIndex` kimseye okunmaz |
| TC benzersizliği | `tcIndex/{tcNo}` yalnızca bir kez, profille aynı işlemde oluşturulur |
| Sözleşme taraf bilgileri | Ad / TC / telefon yazanın kendi profiliyle aynı olmalı |
| İmza tarihleri | Sunucu saati zorunlu (`== request.time`), geriye dönük tarih yazılamaz |
| Kilit | Kiracı imzaladıktan sonra hiçbir madde değişmez; aktif sözleşmede yalnızca süre dolunca durum değişir |
| Ödemeler | Dekont tutarı kiranın tam katı; dekont ve kapsadığı aylar aynı işlemde ve tutarlı; kiracı kendi dekontunu onaylayamaz |
| Dosya boyutları | İmza ≤ ~50 KB, dekont ≤ ~700 KB ve yalnızca PNG/JPEG/PDF |

## Bilinen sınır (sonraki adım)

**E-posta doğrulaması yok.** Kiracı, sözleşmeyi giriş yaptığı e-posta adresiyle görür.
Henüz kayıt olmamış bir kiracının e-postasıyla başka biri önce kayıt olursa, o adrese
gönderilmiş sözleşmeyi (ev sahibinin adı, telefonu, IBAN'ı dahil) görebilir.

Önerilen çözüm: kayıtta Firebase Auth ile doğrulama e-postası göndermek, doğrulanmamış
hesaba sözleşme listesini göstermemek ve kurallarda kiracı okuma/imza koşullarına
`request.auth.token.email_verified == true` eklemek. Kayıt akışını ve mevcut hesapları
etkilediği için teslim sonrasına bırakıldı.
