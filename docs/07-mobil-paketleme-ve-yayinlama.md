# Faz 7: Paketleme, Mobil Derleme (Android & iOS) ve Mağaza Yayınlama

LÖVE ile yazdığınız aynı Lua kod tabanını hem **Masaüstü (Windows/macOS/Linux)** hem **Android** hem de **iOS** için paketleyebilirsiniz. Ancak mobil mağaza yayınlama süreci kendi teknik kurallarına ve yasal/mali gereksinimlerine sahiptir.

---

## 7.1 Ortak İlk Adım: `game.love` Dosyasını Oluşturma

LÖVE oyunları, proje dosyalarının kök dizininde `main.lua` olacak şekilde sıkıştırılmış standart bir `.zip` dosyasıdır — yalnızca uzantısı `.love` yapılır.

- **Dikkat Edilecek Hata:** Üst klasörü (`snake/`) değil, **içindeki dosyaları** (`main.lua`, `conf.lua`, `src/`, `assets/`, `libs/`) sıkıştırmalısınız. `docs/`, `tests/`, `.git/` klasörlerini `.love` içine **eklemeyin**.
- Windows PowerShell (Windows 10/11 dahili `tar` ile — önerilen yöntem):
  ```powershell
  New-Item -ItemType Directory -Force -Path dist | Out-Null
  tar -a -c -f dist/game.zip main.lua conf.lua src assets libs
  Move-Item dist/game.zip dist/game.love -Force
  ```
  - **Kritik Windows PowerShell 5.1 Uyarısı:** PowerShell 5.1'in yerleşik `Compress-Archive` komutu ZIP içine yolları ters eğik çizgi (`src\game\snake.lua`) ile yazar; bu durum Android/iOS/Linux üzerindeki LÖVE (PhysFS) motorunda alt klasörlerin bulunamamasına yol açabilir. Her zaman `tar -a -c -f` (veya 7-Zip `7z a -tzip`) kullanarak standart `/` (ileri eğik çizgi) içeren ZIP oluşturun.
- **Test:** `lovec dist/game.love` komutu ile paketlenmiş oyunun eksiksiz açıldığını doğrulayın.
- **Büyük/Küçük Harf Kuralı (Case-Sensitivity):** Windows dosya adlarında büyük/küçük harf ayrımı yapmaz ama **Android ve iOS (Linux/Unix tabanlı) yapar!** Kodda `"assets/images/Snake.png"` yazıp dosya adı `snake.png` ise oyun Windows'ta çalışır ama **telefonda çöker**. Tüm dosya ve klasör adlarını **tamamen küçük harf (`snake_case`)** kullanın.

---

## 7.2 Mobil Yaşam Döngüsü (Lifecycle) Uyumları

Mobil paketleme öncesi `main.lua` içinde şu 5 mobil olayı mutlaka yönetin:

1. **Arka Plana Geçiş (`love.focus`):** Telefon çaldığında veya kullanıcı ana ekrana döndüğünde `focus == false` olur → oyun aktifse anında `PauseState`'e geçin ve `love.audio.pause()` ile tüm sesleri/müziği susturun (`focus == true` olduğunda yalnızca ses ayarı açıksa müziği sürdürün).
2. **Ekran Uykusu (`love.window.setDisplaySleepEnabled`):** Aktif oynanış (`PlayState`) sırasında `love.window.setDisplaySleepEnabled(false)` ile ekranın kararmasını engelleyip menü/duraklatma ekranlarında tekrar `true` yapabilirsiniz.
3. **Düşük Bellek Uyarısı (`love.lowmemory`):** İşletim sistemi RAM daralınca çağırır → `collectgarbage()` çalıştırarak gereksiz önbelleği temizleyin.
4. **Android Geri Tuşu:** Android'in fiziksel/sanal geri tuşu LÖVE'de `love.keypressed(key)` içine `"escape"` olarak gelir:
   - Oyun içindeyken → Duraklat menüsünü aç.
   - Duraklat / Ayarlar menüsündeyken → Bir önceki ekrana dön.
   - Ana menüdeyken → Çıkış onayı göster veya `love.event.quit()`.
5. **Hızlı Veri Kaydetme:** Mobilde işletim sistemi arka plandaki uygulamayı haber vermeden kapatabilir (`love.quit` her zaman çağrılmayabilir). Bu yüzden yüksek skor kırıldığında veya ayar değiştiğinde **anında diske kaydedin**.

---

## 7.3 Android Derleme ve Google Play Yayınlama (`love-android`)

LÖVE oyunlarını Android'e derlemenin resmi yolu **[love-android](https://github.com/love2d/love-android)** deposudur.

### A. Gereksinimler
- **Java Development Kit (JDK 17)** (Gradle ile uyumlu sürüm).
- **Android Studio** (Android SDK, Build-Tools ve **NDK** kurulumu için).
- `love-android` deposunun **LÖVE 11.5** ile eşleşen kararlı sürümü (`11.5` tag/branch).

### B. Adım Adım Android Derleme Akışı
1. **Hızlı Test (Ön Doğrulama — Opsiyonel):** Mağaza derlemesine geçmeden önce telefonunuza Google Play'den resmi **LÖVE for Android** uygulamasını kurup `game.love` dosyasını telefonunuzda açarak oyununuzu 2 dakikada gerçek cihazda test edebilirsiniz.
2. **`love-android` Projesini Hazırlama:**
   - `love-android` deposunu klonlayın.
   - `game.love` dosyanızı `app/src/embed/assets/game.love` yoluna yerleştirin.
3. **Kimlik ve Ayarları Özelleştirme (`app/build.gradle` & `AndroidManifest.xml`):**
   - `applicationId`: Benzersiz paket adı verin (ör. `com.adiniz.advancedsnake`). Yayınlandıktan sonra değiştirilemez!
   - `versionCode` (her yüklemede artan tam sayı: `1, 2, 3...`) ve `versionName` (`"1.0.0"`).
   - `android:screenOrientation="portrait"` (Dikey kilit — tasarımınıza göre).
   - Uygulama adı (`strings.xml`) ve tüm çözünürlüklerde uygulama ikonları (`mipmap-mdpi` ... `mipmap-xxxhdpi` / Adaptive Icon).
4. **İmzalama Anahtarı (Keystore) Oluşturma:**
   - `keytool` ile `.jks` / `.keystore` dosyası üretin.
   - **HAYATİ UYARI:** Bu anahtarı ve şifresini kaybederseniz oyuna bir daha güncelleme yükleyemezsiniz! (Google Play App Signing etkinleştirilse bile yükleme anahtarını güvenle yedekleyin ve **asla Git'e atmayın**).
5. **Derleme Komutları:**
   - Telefonda doğrudan kurup test etmek için (APK):
     ```powershell
     .\gradlew assembleEmbedNoRecordRelease
     ```
   - **Google Play Store yüklemesi için (AAB — Android App Bundle zorunludur):**
     ```powershell
     .\gradlew bundleEmbedNoRecordRelease
     ```
   - *(Not: `NoRecord` varyantı gereksiz mikrofon iznini kaldırır; yılan oyununda mikrofon gerekmediği için Play Store incelemesinde sorun yaşamamak adına `NoRecord` tercih edilmelidir.)*

### C. Google Play Console Yayın Süreci
- **Geliştirici Hesabı:** Tek seferlik **$25 USD** kayıt ücreti.
- **Kapalı Test (Closed Testing) Kuralı:** Google Play'in yeni bireysel geliştirici hesapları için uyguladığı politika gereği, üretime (Production) geçmeden önce belirli sayıda test kullanıcısının (güncel politikada **12+ test kullanıcısı, kesintisiz 14 gün**; yayın anında Google Play Console'dan güncel sayıyı doğrulayın) uygulamayı kapalı testte denemesi gerekir.
- **Target API Level ve 64-bit Uyumluluğu:** Google Play her yıl minimum `targetSdk` (Android API seviyesi) şartını yükseltir ve 64-bit (`arm64-v8a`) zorunludur. `love-android` içindeki `app/build.gradle` dosyasında `targetSdk` değerinin yayın tarihindeki Google Play şartını karşıladığını doğrulayın.
- **Reklam (AdMob) ve Uygulama İçi Satın Alma (IAP) Gerçeği:** LÖVE içinde yerleşik reklam veya ödeme SDK'sı **yoktur**. AdMob veya Google Play Billing eklemek için `love-android` projesinde Java/Kotlin (iOS'ta Swift/Obj-C) köprü kodu yazmak gerekir. İlk oyununuz (V1.0) için reklam/IAP karmaşıklığına girmeden ücretsiz (portföy/deneyim odaklı) veya tek seferlik ücretli yayınlamak çok daha sağlıklıdır.
- **Gerekli Mağaza Materyalleri:**
  - 512x512 px yüksek çözünürlüklü uygulama ikonu,
  - 1024x500 px Özellik Grafiği (Feature Graphic),
  - En az 2–4 adet telefon ekran görüntüsü (screenshot),
  - **Gizlilik Politikası URL'si** (veri toplamasanız bile basit bir statik sayfa — ör. GitHub Pages — gereklidir),
  - Veri Güvenliği (Data Safety) formu ve İçerik Derecelendirme (IARC) anketi.

---

## 7.4 iOS Derleme ve App Store Yayınlama (`love-ios`)

iOS yayınlamak teknik olarak mümkündür ancak **donanım ve maliyet kısıtları** vardır:

### A. Zorunlu Gereksinimler (Gerçekçi Beklenti)
- **macOS bilgisayar + Xcode** zorunludur (Windows bilgisayarda doğrudan iOS `.ipa` derlenip imzalanamaz; ya bir Mac gerekir ya da ücretli bulut Mac servisleri / CI kullanılır).
- **Apple Developer Program:** Yıllık **$99 USD** abonelik ücreti.

### B. iOS Derleme Akışı
1. Resmi LÖVE indirme sayfasından **LÖVE 11.5 iOS kaynak paketini** (Xcode projesi) indirin.
2. Xcode'da `love.xcodeproj` projesini açın, `game.love` dosyasını `Copy Bundle Resources` içine ekleyin.
3. Bundle Identifier (`com.adiniz.advancedsnake`), Display Name, App Icon seti ve `Info.plist` yönelim ayarlarını (Portrait) yapılandırın.
4. `Product → Archive` ile derleyip **TestFlight** üzerinden kendi iPhone'unuzda ve test kullanıcılarında deneyin.
5. **App Store Connect** üzerinden ekran görüntüleri, gizlilik bilgileri ve inceleme notlarıyla yayına gönderin.

> **Stratejik Tavsiye:** İlk oyununuzsa ve elinizde Mac yoksa, önce **Masaüstü (Windows/itch.io) + Android (Google Play)** ile yayına çıkın. Oyun ilgi görür ve süreçte deneyim kazanırsanız ikinci adımda iOS'u ekleyin.

---

## 7.5 Masaüstü Dağıtımı (Ücretsiz ve Hızlı İlk Yayın)

Mobil mağaza onay süreçlerini beklemeden ilk oyunculara ulaşmak için **itch.io** harika bir platformdur:
- Windows için tek `.exe` oluşturma — **CMD** komutu (PowerShell'de `copy` farklı çalıştığı için `cmd /c` ile çalıştırın):
  ```powershell
  cmd /c copy /b love.exe+dist\game.love dist\SnakeGame.exe
  ```
  Ardından LÖVE kurulum klasöründeki gerekli `.dll` dosyalarını (`SDL2.dll`, `lua51.dll`, `love.dll` vb.) ve `license.txt` dosyasını `SnakeGame.exe` ile aynı klasöre koyup `.zip` haline getirin.
- `itch.io` ücretsizdir, 10 dakikada yayınlanır ve erken oyuncu geri bildirimi toplamak için mükemmeldir.

---

## 7.6 Yayın Sonrası (Post-Launch)

- **Sürümleme (SemVer):** `1.0.0` (Major.Minor.Patch) düzenini izleyin.
- **Çökme Takibi:** Google Play Console "Android Vitals" (ANR ve Crash oranları) panelini haftalık kontrol edin.
- **Güncelleme Döngüsü:** Oyuncu yorumlarındaki kontrol hassasiyeti, zorluk dengesi ve yeni harita/skin taleplerini küçük güncellemelerle (`1.0.1`, `1.1.0`) ekleyin.

---

## Faz 7 — Bitti Tanımı (Definition of Done)

- [ ] Tüm dosya adları küçük harf (`snake_case`) ve `game.love` paketi bağımsız çalışıyor.
- [ ] `love.focus`, `love.lowmemory` ve Android Geri Tuşu (`escape`) yönetiliyor.
- [ ] `NoRecord` (mikrofon izinsiz) Android release APK gerçek cihazda test edildi.
- [ ] Keystore güvenli yerde (Git dışında) yedeklendi ve imzalı `.aab` üretildi.
- [ ] Mağaza görselleri, gizlilik politikası sayfası ve kapalı test planı hazır.

---

**Sonraki Adım:** [Faz 8 — Öğrenme Yol Haritası, Riskler ve Ana Kontrol Listesi](./08-ogrenme-kaynaklari-ve-kontrol-listesi.md)
