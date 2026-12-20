# BursaRay Simulator 16 – iOS kabuğu (WKWebView)

Mevcut **Unity WebGL** çıktısını (ZIP) değiştirmeden, çevrimdışı çalışan yerel bir iOS uygulamasına saran Xcode projesi.

## ÖNCE BUNU OKUYUN: Durum

| Konu | Durum |
|---|---|
| Xcode projesi, Swift kaynakları, Info.plist, varlıklar, betikler | Hazır |
| `Game/` klasörü | ZIP'teki dosyalar **birebir** kopyalandı (SHA-256 ile doğrulandı), hiçbiri değiştirilmedi |
| Proje dosyasının (`project.pbxproj`) sözdizimi ve iç başvuruları | Otomatik denetlendi (ayrıştırma + tanımsız kimlik yok) |
| Swift kodunun **derlenmesi** | **YAPILMADI.** Bu proje Linux'ta hazırlandı; Xcode/Swift derleyicisi yoktu |
| Simülatör / gerçek cihazda **çalıştırma** | **YAPILMADI** |
| **.ipa dosyası** | **ÜRETİLMEDİ.** IPA yalnızca macOS + Xcode'da derlenerek oluşur. Bu pakette IPA yoktur |

İlk derlemede küçük hatalar çıkabilir. Çıkarsa Xcode'un hata metnini iletin, düzeltilir.

## Eksik olanlar (bende olmayan / sizin sağlamanız gereken)

1. **Unity kaynak projesi** (Assets, ProjectSettings, sahneler). Yalnızca WebGL çıktısı var; oyunun kendisinde bir değişiklik (bellek ayarı, dokunmatik kontroller, mobil arayüz, hata düzeltme) yapılamaz. Bunlar için Unity projesi gerekir.
2. **Apple Developer hesabı, Team ID, imzalama sertifikası ve provisioning profile.** İmzalı IPA için şart. Ücretsiz Apple Kimliği ile yalnızca kendi cihazınıza, 7 gün geçerli kurulum yapılır.
3. **Benzersiz Bundle ID.** Projede yer tutucu var: `com.example.bursaray`. Kendi alan adınızla değiştirin.
4. **Gerçek uygulama simgesi.** `Assets.xcassets/AppIcon.appiconset/icon-1024.png` basit bir yer tutucudur (1024×1024, alfa kanalsız PNG ile değiştirin).
5. **macOS + Xcode 15 veya üstü** (derleme için).
6. ZIP'te Unity'nin varsayılan şablon dosyaları (`style.css`, favicon, logo, ilerleme çubuğu) yok. `index.html` bunları kullanmıyor, bu yüzden bir eksik yaratmıyor. Ama yükleme ilerleme çubuğu oyunun içinde yok; bu yüzden uygulama kendi "Yükleniyor…" göstergesini ekler.
7. `StreamingAssets/UnityServicesProjectConfiguration.json` oyunda Unity Services/IAP paketlerinin bulunduğunu gösteriyor. Çevrimdışıyken bu servisler çalışmaz. Oyunun ana işlevi etkilenmemelidir ama doğrulamadım.

## Klasör yapısı

```
BursaRay.xcodeproj/          Xcode projesi (+ paylaşılan "BursaRay" şeması)
BursaRay/
  AppDelegate.swift          ses oturumu, ekranın kararmasını engelleme
  SceneDelegate.swift        pencere + oyun ekranı
  GameViewController.swift   WKWebView, tam ekran, yönlendirme, yükleniyor göstergesi
  LocalSchemeHandler.swift   bursaray://game/... isteklerini paketteki Game/ klasöründen servis eder
  Config.swift               tüm ayarlar (güvenli alan, yönlendirme, çözünürlük sınırı…)
  Info.plist
  Assets.xcassets/           simge + açılış rengi
  Game/                      Unity WebGL çıktısı (DEĞİŞTİRİLMEDİ)
scripts/
  verify_game.sh             Game/ klasörünü denetler (eksik dosya, sıkıştırma)
  sync_game.sh               yeni WebGL ZIP'ini uygulamaya aktarır
  build_ipa.sh               İMZALI ipa (Apple hesabı gerekir)
  build_unsigned_ipa.sh      İMZASIZ ipa (yan yükleme araçları için)
ExportOptions/               development / ad-hoc / app-store dışa aktarma ayarları
.github/workflows/           GitHub Actions: macOS'ta imzasız IPA derler
project.yml                  Yedek: XcodeGen ile projeyi yeniden üretme
```

## Nasıl çalışır

- Oyun dosyaları uygulama paketine **klasör referansı** olarak (`Game/`) girer, hiçbir şey internetten indirilmez.
- WKWebView `file://` altında Unity'nin `.wasm` ve `.data` dosyalarını okuyamaz. Bu yüzden özel bir URL şeması (`bursaray://game/index.html`) kullanılır. `LocalSchemeHandler`, istekleri paketteki dosyalardan, doğru `Content-Type` ile (örn. `.wasm.unityweb` → `application/wasm`) ve parça parça (1 MB) yanıtlar. Yerel HTTP sunucusu ve ağ izni yoktur.
- Sayfaya (oyun dosyalarına dokunmadan) küçük bir betik eklenir: çözünürlük sınırı, seçim/büyüteç/yakınlaştırma kapatma, hata günlüğü, ilk çizimde "Yükleniyor"u kapatma.
- Dış adreslere gezinme engellenir (uygulama çevrimdışıdır).

## Derleme ve çalıştırma (macOS)

1. `BursaRay.xcodeproj` dosyasını Xcode ile açın.
2. Sol üstte **BursaRay** projesi > **Signing & Capabilities**:
   - **Team**: kendi Apple Kimliğinizi / geliştirici ekibinizi seçin.
   - **Bundle Identifier**: `com.example.bursaray` yerine benzersiz bir değer yazın.
3. Üstte hedef olarak bir iPhone simülatörü seçip **Run (⌘R)**. Simülatörde WebGL çalışır ama performans cihazı yansıtmaz.
4. Gerçek cihaz için iPhone'u bağlayın, hedef olarak seçin, **Run**. İlk seferde iPhone'da: Ayarlar > Gizlilik ve Güvenlik > **Geliştirici Modu**'nu açın, ardından Ayarlar > Genel > VPN ve Aygıt Yönetimi bölümünden geliştiriciye güvenin.
5. Xcode projeyi açamazsa/hata verirse: `brew install xcodegen && xcodegen generate` ile projeyi yeniden üretin; o da olmazsa Xcode'da yeni bir iOS App projesi açıp `BursaRay/*.swift`, `Info.plist`, `Assets.xcassets` dosyalarını ve `Game` klasörünü (**"Create folder references"** seçeneğiyle, mavi klasör) sürükleyin.

## IPA üretme

### A) Xcode ile (en kolay)
**Product > Archive** > Organizer açılır > **Distribute App** > yöntemi seçin:
- *Development*: kayıtlı cihazlarınıza.
- *Ad Hoc*: kayıtlı (en çok 100) cihaza dağıtım.
- *App Store Connect*: TestFlight / App Store.

Not: Ad Hoc ve Development için cihazın UDID'sinin geliştirici hesabınıza kayıtlı olması gerekir.

### B) Komut satırı (imzalı)
```bash
TEAM_ID=ABCDE12345 BUNDLE_ID=com.sirketiniz.bursaray ./scripts/build_ipa.sh development   # veya ad-hoc | app-store
# çıktı: build/export/*.ipa
```
`ExportOptions/*.plist` içindeki `__TEAM_ID__` betik tarafından doldurulur. Xcode 15.3+ eski `ad-hoc` / `app-store` adlarını uyarıyla kabul eder; uyarı çıkarsa `release-testing` / `app-store-connect` yazabilirsiniz.

### C) İmzasız IPA (Apple hesabı olmadan)
```bash
./scripts/build_unsigned_ipa.sh        # çıktı: build/BursaRay-unsigned.ipa
```
Bu dosya **tek başına telefonda açılmaz**; AltStore, Sideloadly gibi araçlarla kendi Apple Kimliğinizle imzalanıp kurulur. GitHub'da `.github/workflows/ios-unsigned.yml` bunu bir macOS sunucusunda otomatik üretir (Actions > "iOS imzasız IPA" > Run workflow). Depo kökü bu klasör olmalıdır.

## App Store notu
Paketlenmiş bir web oyunu, App Store incelemesinde "yeterli işlevsellik/özgünlük" açısından sorgulanabilir. Oyun özgün ve eksiksiz bir deneyim sunuyorsa genelde sorun olmaz, ama garanti veremem. Ayrıca oyunun içindeki marka, isim ve görsellerin yayın haklarının sizde olduğundan emin olun. TestFlight / Ad Hoc dağıtımda bu risk çok daha düşüktür.

## Oyunu güncelleme
```bash
./scripts/sync_game.sh YeniBursaRay-WebGL.zip   # denetler, Game/ klasörünü değiştirir
```
**Sıkıştırma:** Bu yapı sıkıştırmasızdır (`.unityweb` dosyaları ham). Unity'de *Compression Format* **Brotli/Gzip** ile dışa aktarılırsa bu kabuk onları açamaz; `verify_game.sh` bunu uyarı olarak yakalar. Unity'de **Disabled** seçin.

## Ayarlar (`Config.swift`)
| Ayar | Varsayılan | Açıklama |
|---|---|---|
| `respectSafeArea` | `true` | Oyun çentik/köşe/ana ekran çubuğunun dışında kalır. `false` = kenardan kenara |
| `landscapeOnly` | `false` | `true` yaparsanız yalnızca yatay |
| `maxPixelRatio` | `2.0` | Render çözünürlüğü sınırı (iPhone yerel değeri 3). Düşük = daha akıcı, yumuşak görüntü |
| `loadingTimeout` | 45 sn | İlk kare gelmezse yükleniyor göstergesi kendiliğinden kapanır |

## Performans ve sınırlar
- Unity, WebGL'i mobil tarayıcılarda resmen **desteklemiyor**; bu uygulama onu iOS'un WebKit motorunda çalıştırır. Başarı oyunun bellek ayarlarına bağlıdır. Bu yapı: **44 MB wasm, 21 MB veri, başlangıç belleği 32 MB, üst sınır 2 GB.** Yoğun sahnelerde iOS web sürecini bellek yüzünden sonlandırabilir; uygulama bu durumda oyunu otomatik yeniden başlatır (ilerleme kaybolur).
- Yapılan iyileştirmeler: çözünürlük sınırı, dosyaların parça parça servisi, ekranın kararmasını engelleme, kaydırma/yakınlaştırma/seçim kapatma, kenar hareketlerini erteleme, Release'te Safari denetleyicisi kapalı.
- Beklenmeyenler: ilk açılışta 44 MB wasm'ın derlenmesi birkaç saniye sürebilir; eski iPhone'larda (3–4 GB RAM altı) kapanma olasılığı yüksektir.
- Oyun içi kayıtlar (PlayerPrefs) WebKit'in IndexedDB'sine yazılır; iOS, uygulama uzun süre kullanılmazsa veya depolama dolarsa bu veriyi silebilir.

## Sorun giderme
- **Beyaz/siyah ekran:** Xcode konsolunda `[BursaRay]` ve `[BursaRay][JS]` satırlarına bakın. `Game/` klasörü pakete **mavi klasör referansı** olarak eklenmiş olmalı (sarı grup değil).
- **"Oyun dosyaları … bulunamadı":** `Game/index.html` pakete girmemiş; Target > Build Phases > Copy Bundle Resources içinde `Game` olmalı.
- **Ses yok:** Unity ses sistemini ilk dokunuştan sonra başlatır; ekrana dokunun. Sessiz modda bile çalacak şekilde ayarlıdır.
- **Safari ile hata ayıklama:** Debug derlemesinde iPhone'da Ayarlar > Safari > Gelişmiş > Web Denetleyicisi açık, Mac'te Safari > Geliştir menüsü.
