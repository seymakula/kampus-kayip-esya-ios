# Kampüs Kayıp Eşya – iOS

BLM4587 Mobil Uygulama Geliştirme (iOS) dönem projesi · 2026–2027 Güz

Öğrencinin kampüste kaybettiği ya da bulduğu bir eşyayı iPhone'undan, fotoğrafını
çekip konumunu işaretleyerek birkaç saniyede ilan olarak paylaşmasını sağlayan
Flutter uygulaması. BLM4581 projesindeki ortak ASP.NET Core Web API'ye bağlanır;
ilan onayı ve yönetim işlemleri web panelindedir.

Drive Linki: https://drive.google.com/drive/folders/1dKBWJc6JHaXjWWPp-cEhPmXTlArdSptC?usp=share_link
## Ekip

| Ad Soyad     | Öğrenci No | Liderlik      |
| ------------ | ---------- | ------------- |
| Barış Coşkun | 23291721   | 1–4. haftalar |
| Şeyma Kula   | 23291513   | 5–9. haftalar |

## Gereksinimler

- Flutter (stable) / Dart `^3.13`
- iOS 16 veya üzeri (iPhone)
- macOS'ta Xcode: imzalama, simülatör ve gerçek cihaz için

## Çalıştırma

```bash
flutter pub get
flutter run                 # bağlı cihaz veya açık simülatör
flutter test                # birim ve widget testleri
flutter analyze
```

Model dosyaları (`*.freezed.dart`, `*.g.dart`) depoya eklenmiştir. Bir modeli
değiştirdikten sonra yeniden üretmek için:

```bash
dart run build_runner build --delete-conflicting-outputs
```

Splash ekranı `pubspec.yaml` içindeki `flutter_native_splash` ayarından üretilir:
`dart run flutter_native_splash:create`

## Klasör yapısı

```
lib/
├── main.dart                 # giriş noktası
├── app/
│   ├── app.dart              # MaterialApp.router, tema
│   ├── config.dart           # API_BASE adresi, zaman aşımı
│   ├── providers/            # Riverpod: storage, ApiClient, repository, oturum
│   ├── router/
│   │   ├── app_routes.dart   # tüm rota yolları (sabitler)
│   │   └── app_router.dart   # go_router yapılandırması, yönlendirmeler
│   ├── shell/main_shell.dart # 5 sekmeli alt menü
│   └── theme/                # renkler, açık/koyu tema
├── data/
│   ├── models/               # freezed modeller (User, Item, Claim, ...)
│   ├── api/                  # ApiClient (dio), AuthInterceptor, AppException
│   ├── mock/                 # API hazır olana kadar örnek veri
│   └── repositories/         # veri erişim arayüzleri ve uygulamaları
├── features/                 # her ekran kendi klasöründe
│   ├── onboarding/  auth/  home/  search/  create_item/  item_detail/
│   ├── my_items/  claims/  messages/  notifications/  map/
│   └── profile/
└── shared/widgets/           # birden çok ekranda kullanılan bileşenler
test/                         # lib/ ile aynı düzende testler
```

## API adresi

Uygulama BLM4581 projesindeki ortak Web API'ye bağlanır. Adres derleme anında
verilir (varsayılan `http://localhost:5080`):

```bash
# Simülatör (API aynı Mac'te)
flutter run --dart-define=API_BASE=http://localhost:5080
# Gerçek iPhone (Mac'in yerel IP'si: ipconfig getifaddr en0)
flutter run --dart-define=API_BASE=http://192.168.1.20:5080
```

Debug derlemede adres uygulamadan da değiştirilebilir: **Profil → Ayarlar →
API adresi**. Kaydedilen adres kalıcıdır ve hemen kullanılır; "Varsayılana dön"
ile `API_BASE`'e dönülür. Gösterimde ağ ve IP değişirse yeniden derlemek
gerekmez. Release derlemede bu alan görünmez.

Telefon ve bilgisayar aynı ağda olmalı; web tarafında Kestrel `http://0.0.0.0:5080`
dinlemeli.

Web API çalışmıyorsa uygulama örnek veriyle açılabilir:

```bash
flutter run --dart-define=USE_MOCK=true
```

### Kullanılan uçlar (ilanlar)

| İstek                 | Yanıt                                        |
| --------------------- | -------------------------------------------- |
| `GET /api/items`      | `{ items, page, pageSize, totalCount }`      |
| `GET /api/items/{id}` | `Item`                                       |
| `GET /api/categories` | `Category[]`                                 |
| `GET /api/locations`  | `Location[]`                                 |
| `POST /api/items`     | Yeni ilan (Onay bekliyor)                    |
| `POST /api/items/{id}/photos` | Fotoğraflar (multipart, alan adı `files`, en fazla 5) |

`/api/items` sorgu parametreleri (hepsi isteğe bağlı): `type` (`Lost` / `Found`),
`q` (başlık ve açıklamada arama), `categoryId`, `locationId`, `from` (ISO-8601 UTC;
bu tarihten sonraki olaylar), `page` (1'den başlar), `pageSize` (varsayılan 10).
Yalnızca yayındaki ilanlar, en yeni önce döner. Fotoğraf adresleri göreli
(`/uploads/x.jpg`) olabilir; uygulama API adresine göre tamamlar.

Fotoğraflar yüklenmeden önce telefonda sıkıştırılır (`data/photos/photo_compressor.dart`):
uzun kenar en fazla 1280 px, JPEG kalite 75, EXIF (GPS konumu dahil) silinir. 4032×3024
bir iPhone fotoğrafı (3–5 MB) böylece yaklaşık 1280×960 ve birkaç yüz KB olur.
Sıkıştırma başarısız olursa özgün dosya gönderilir.

## Durum yönetimi (Riverpod)

Kökte `ProviderScope` vardır. Temel provider'lar `lib/app/providers/` altında:

| Provider                 | Ne döner                                                  |
| ------------------------ | --------------------------------------------------------- |
| `secureStorageProvider`  | `FlutterSecureStorage` (iOS'ta Keychain)                  |
| `apiClientProvider`      | Tek `Dio` örneği + `AuthInterceptor` (token ekler, 401'de çıkış) |
| `itemRepositoryProvider` | `ApiItemRepository`; `USE_MOCK=true` ile `MockItemRepository` |
| `authRepositoryProvider` | `ApiAuthRepository`; `USE_MOCK=true` ile `MockAuthRepository` |
| `authStateProvider`      | Oturum durumu (`status`: `unknown` / `signedOut` / `signedIn`, `user`) |

Veri ekranları `AsyncNotifier` + ortak `AsyncValueView` kalıbını kullanır.
İlan listeleri sayfalıdır: `PagedItemsNotifier`'dan türeyen sınıf yalnızca
`fetchPage(page)` yazar, ekran `PagedItemListView` ile gösterir (aşağı çekip
yenileme, sona gelince sonraki sayfa). Örnekler: `features/home/item_list_provider.dart`,
`features/search/search_providers.dart`. Repository'ler `DioException`
yerine `AppException` (`NetworkException`, `ServerException`,
`ValidationException`, `UnauthorizedException`) fırlatır; mesajlar Türkçedir.

## Oturum

| İstek                     | Gövde                                                   | Yanıt                  |
| ------------------------- | ------------------------------------------------------- | ---------------------- |
| `POST /api/auth/login`    | `email, password`                                       | `{ token, expiresAt }` |
| `POST /api/auth/register` | `fullName, email, studentNo, password, confirmPassword` | `{ token, expiresAt }` |
| `GET /api/auth/me`        | —                                                       | `{ id, fullName, email, studentNo }` |

`id` metindir (ASP.NET Identity), `studentNo` boş olabilir, `expiresAt` ISO-8601 UTC.
Yanlış şifre `401`, alan hataları `400` + `ProblemDetails.errors` (`{ "Email": ["..."] }`)
döner; `errors` anahtarı form alanıyla eşleşiyorsa hata o alanın altında, eşleşmiyorsa
kısa mesajla gösterilir.

Token Keychain'de (`jwt`, `expiresAt`) saklanır. Açılışta süresi geçmemiş token varsa
`GET /api/auth/me` ile doğrulanır ve giriş ekranı görünmeden ana sayfa açılır. `401`
token'ı siler; ağ hatasında giriş ekranı açılır ama token kalır, sonraki açılışta
yeniden denenir. Yönlendirme `app_router.dart` içinde oturum durumuna bakar: oturum
değişince kendiliğinden giriş veya ana sayfaya geçilir.

## Gezinme

| Yol              | Ekran                                   |
| ---------------- | --------------------------------------- |
| `/splash`        | Açılışta oturum kontrol edilirken       |
| `/onboarding`    | İlk açılış tanıtımı                     |
| `/login`         | Giriş                                   |
| `/register`      | Kayıt                                   |
| `/`              | **Ana Sayfa** sekmesi (Kayıp / Bulunan) |
| `/search`        | **Ara** sekmesi                         |
| `/create`        | **Yeni İlan** sekmesi                   |
| `/messages`      | **Mesajlar** sekmesi                    |
| `/profile`       | **Profil** sekmesi                      |
| `/items/:id`     | İlan detayı (alt menünün üstünde)       |
| `/items/:id/photos?i=N` | Tam ekran fotoğraf galerisi (N. fotoğraftan) |
| `/notifications` | Bildirimler (alt menünün üstünde)       |
| `/map`           | Harita (ana sayfadaki harita düğmesi)   |
| `/profile/my-items` | İlanlarım                            |
| `/claims/mine`   | Talepler, "Taleplerim" sekmesi          |
| `/claims/incoming` | Talepler, "Gelen talepler" sekmesi    |
| `/claims/:id/chat` | Sohbet (bildirimlerdeki bağlantıyla aynı) |
| `/settings`      | Ayarlar (Profil'den, alt menünün üstünde) |

Sekmeler `StatefulShellRoute.indexedStack` ile kurulur; her sekme kendi
gezinme geçmişini korur. Yollar elle yazılmaz, `AppRoutes` sabitleri kullanılır:

```dart
context.push(AppRoutes.itemDetail(item.id));
```

## Talepler ve bildirimler

| İstek                                  | Ne için                                   |
| -------------------------------------- | ----------------------------------------- |
| `GET /api/items/mine`                  | İlanlarım (her durumda, ret sebebiyle)    |
| `GET /api/claims/mine`                 | Taleplerim                                |
| `GET /api/claims/incoming`             | Gelen talepler (soru, cevap, not)         |
| `POST /api/claims/{id}/approve`        | Onayla (aynı ilana gelen diğer bekleyenler reddedilir) |
| `POST /api/claims/{id}/reject`         | Reddet                                    |
| `GET /api/notifications?page=N`        | Bildirimler, sayfa başına 50, en yeni önce |
| `POST /api/notifications/{id}/read`    | Okundu                                    |
| `POST /api/notifications/read-all`     | Tümünü okundu say                         |

Başka bir cihazdan karar verilmiş talep `409` döner; uygulama sunucunun mesajını
gösterip listeyi yeniler.

Yeni bildirim iki yoldan gelir: SignalR `Notify` olayıyla anında ve uygulama
açıkken 30 saniyede bir (ayrıca uygulama öne gelince) yapılan kontrolle. Aynı
bildirim iki kez gösterilmez. Okunmamış bildirim için telefonda yerel bildirim
(`flutter_local_notifications`) gösterilir; açık olan sohbetin mesajı için
gösterilmez. Bildirime dokununca `linkUrl`'e göre ilgili ekran açılır.

Bildirim izni: iOS izin penceresini bir kez gösterir. Bu yüzden ilk girişte
pencere hemen açılmaz; ana sayfa listesinin başında kısa bir açıklama kartı çıkar
("İzin ver" / "Şimdi değil"). "Şimdi değil" denirse Bildirimler ekranında yeniden
açma satırı görünür. Cevap telefonda saklanır (`notification_prompt`).

Rozetler: ana sayfadaki zil okunmamış bildirim sayısını, alt menüdeki Mesajlar
sekmesi okunmamış mesajı olan sohbet sayısını gösterir (9'dan fazlası `9+`).

## Harita ve izinler

Harita `flutter_map` ile OpenStreetMap döşemelerini kullanır (API anahtarı
gerekmez); istekler `userAgentPackageName` ile gider, haritada © OpenStreetMap
atfı vardır. Yayındaki ilanlar (en fazla 200) binalarının üstünde, bina başına
sayılı tek işaretle görünür: hepsi kayıpsa kırmızı, hepsi bulunansa yeşil, ikisi
birdense koyu. İşarete dokununca o binanın ilanları alttan açılır.

- Liste ucu ilanla birlikte koordinat göndermez; koordinat `GET /api/locations`'tan
  bina numarasıyla eşleştirilir.
- **Binaların koordinatı web'de görevli panelinden girilir** (Admin → Konumlar →
  Enlem / Boylam). Koordinatı olmayan binalardaki ilanlar haritanın altındaki
  "Konumu girilmemiş binalarda N ilan" listesinden açılır.
- Harita kampüs sınırına kilitlidir (`CameraConstraint.containCenter`): sınır,
  koordinatı girilmiş binaları ~1 km payla çevreleyen dikdörtgendir.

İzin reddedildiğinde akış tıkanmaz:

| İzin            | Reddedilirse                                                  |
| --------------- | ------------------------------------------------------------- |
| Kamera          | Alt sayfa: Galeriden seç / Ayarları aç / Fotoğrafsız devam et |
| Fotoğraf arşivi | Alt sayfa: Kamerayla çek / Ayarları aç / Fotoğrafsız devam et |
| Konum (ilan formu) | "Listeden seç" ile bina listesi; kalıcı retde "Ayarları aç" |
| Konum (harita)  | Harita çalışmaya devam eder; "buradasın" noktası gösterilmez  |
| Bildirim        | Uygulama içi Bildirimler ekranı ve rozetler çalışmaya devam eder |

Simülatörde kamera yoktur; Kamera'ya basınca "Kamera kullanılamıyor" mesajındaki
**Galeri** kısayolu çıkar.

## Testler

```bash
flutter test                # bütün testler
flutter test --coverage     # coverage/lcov.info
```

329 test: birim testleri (kurallar, eşleştirme, gruplama, API yanıtlarının
okunması) ve uygulamayı sahte veriyle açıp ekranlarda dokunan widget testleri
(giriş/kayıt, liste ve arama, ilan aç, talepler, sohbet, bildirimler, harita,
izin akışları, çevrimdışı durum, küçük ekran taşması). Kapsam (üretilen model
dosyaları hariç) %92. Test edilmeyen satırların çoğu telefonun eklentilerini
saran ince katmanlardır (SignalR bağlantısı, kamera, konum, yerel bildirim).

`test/app/theme_contrast_test.dart` uygulamanın yazı tiplerini yükleyip çizilen
pikselleri ölçtüğü için sonucu işletim sistemine göre değişir: macOS'ta hepsi
geçer, Windows'ta 6 durum yazı çiziminden dolayı geçmez.

## Çalışma düzeni

- Her iş için ayrı dal: `hNN/kisa-aciklama` (ör. `h02/giris-kayit`).
- Commit mesajı: `Hafta N (Ad): yapılan iş`.
- İki üye de kendi GitHub hesabıyla en az haftada bir push yapar.
- Push öncesi `flutter analyze` ve `flutter test` temiz olmalı.

## Haftalık plan (özet)

| Hafta | Lider | Barış                                        | Şeyma                                        |
| ----- | ----- | -------------------------------------------- | -------------------------------------------- |
| 1     | Barış | Proje yapısı, README, tema, router, alt menü | Modeller, mock veri, açılış ve tanıtım       |
| 2     | Barış | Giriş/kayıt ekranları, ana sayfa kartları    | dio API istemcisi, Riverpod kurulumu         |
| 3     | Barış | Liste API'den, yenileme, sonsuz kaydırma, ara | Giriş API'si, Keychain, otomatik giriş       |
| 4     | Barış | İlan detayı, fotoğraf galerisi               | Profil, ayarlar, çıkış                       |
| 5     | Şeyma | Fotoğraf sıkıştırma ve yükleme               | İlan aç formu, kamera/galeri, konum          |
| 6     | Şeyma | İlanlarım, talepler, onayla/reddet           | "Bu benim" talebi, eşleşmeler                |
| 7     | Şeyma | Bildirimler, rozet, yerel bildirim           | SignalR sohbet                               |
| 8     | Şeyma | Harita, izin reddi akışları                  | Karanlık mod, yükleniyor/boş/hata durumları  |
| 9     | Şeyma | Widget testleri, hata düzeltme               | Gerçek cihaz testi, demo videosu             |
