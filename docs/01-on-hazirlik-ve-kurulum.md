# Faz 1: Ön Hazırlık, Kavramlar ve Geliştirme Ortamı Kurulumu

Hiç oyun geliştirmemiş biri için ilk adım, doğrudan yüzlerce satır kod yazmak değil; **oyunun nasıl çalıştığını anlamak** ve **sağlam bir geliştirme ortamı kurmak**tır.

---

## 1.1 Oyun Geliştirmede 4 Temel Kavram

### 1. Oyun Döngüsü (Game Loop)
Bir oyun, siz ekrana baktığınız sürece saniyede 60 (veya 120) kez tekrar eden bir döngüdür. LÖVE (Love2D) bu döngüyü 3 ana fonksiyonla yönetir:

```lua
function love.load()
    -- Oyun açıldığında YALNIZCA 1 KEZ çalışır.
    -- Görselleri, sesleri, fontları ve başlangıç değişkenlerini burada yükleriz.
end

function love.update(dt)
    -- Her karede (frame) çalışır. Oyun mantığı buradadır:
    -- Girdileri işleme, yılanı hareket ettirme, çarpışma kontrolü, zamanlayıcılar.
    -- dt (delta time): Bir önceki kareden bu yana geçen saniye (örn. 60 FPS'te ~0.0166 sn).
end

function love.draw()
    -- Her karede update'ten sonra çalışır. YALNIZCA çizim yapılır.
    -- Burada oyun durumunu (skor, konum vb.) DEĞİŞTİRMEMELİSİNİZ.
end
```

### 2. FPS ve Delta Time (`dt`)
- Bilgisayarınız oyunu 144 FPS'te, eski bir telefon 30 FPS'te çalıştırabilir.
- Eğer yılanı her karede `x = x + 5` diye ilerletirseniz, 144 FPS'te oyun neredeyse **5 kat hızlı** çalışır.
- Çözüm: Hareketleri ve zamanlayıcıları her zaman `dt` ile çarpmak (`x = x + hiz * dt`) veya Faz 3'te göreceğimiz **Fixed Timestep (Sabit Mantık Adımı)** kullanmaktır.

### 3. 2D Koordinat Sistemi
LÖVE'de (ve çoğu 2D motorda):
- `(0, 0)` noktası ekranın **sol üst** köşesidir.
- `x` sağa doğru artar.
- `y` **aşağıya** doğru artar (matematik dersindeki grafiğin tersine).

### 4. Fizik Motoru Gerçekten Gerekli mi?
LÖVE içinde **Box2D** tabanlı güçlü bir 2D fizik motoru (`love.physics`) yerleşik gelir. Ancak **yılan oyununda `love.physics` kullanmamalısınız**. Neden?

| Yaklaşım | Uygun Olduğu Oyunlar | Yılan Oyunu İçin Uygunluk |
| :--- | :--- | :--- |
| **Box2D (`love.physics`)** | Angry Birds, araba fiziği, yerçekimli platform/ragdoll oyunları | **Uygun değil.** Yılanın kendi segmentleri, duvarlar ve yemle etkileşimi katı cisim fiziği (kütle, sürtünme, sekme) gerektirmez; Box2D gereksiz karmaşıklık ve beklenmedik "takılma/titreme" hataları üretir. |
| **Izgara (Grid) + Özel Çarpışma** | Klasik ve gelişmiş Snake, Pac-Man, roguelike, bulmaca | **İdeal.** Hücre tabanlı çarpışma kontrolü `O(1)` hızındadır, %100 deterministiktir ve sıfır fizik hatası üretir. |
| **Daire / AABB Mesafe Kontrolü** | Slither.io tarzı serbest analog yılan | Serbest hareket seçilirse yalnızca basit `mesafe < r1 + r2` formülü yeterlidir; yine Box2D gerekmez. |

> **Özet Karar:** Bu projede harici/ağır fizik motoru yerine **kendi basit çarpışma mantığımızı** (Grid veya Daire/AABB) yazacağız. Bu hem öğrenme eğrisini düşürür hem mobil performansı maksimize eder.

---

## 1.2 Lua Diline Hızlı Giriş (Bilmeniz Gereken 7 Kritik Kural)

Lua öğrenmesi en kolay dillerden biridir ancak başka dillerden gelenleri veya yeni başlayanları şaşırtan birkaç özelliği vardır:

1. **Her şey Tablodur (`table`):** Lua'da dizi (array), sözlük (map/dict) ve nesne (object) aynı veri yapısıyla temsil edilir: `{}`.
2. **İndeksler 1'den Başlar:** Dizilerde ilk eleman `tablo[0]` değil, `tablo[1]`'dir.
3. **Varsayılan Değişkenler Globaldir:** Değişken tanımlarken neredeyse her zaman `local` yazın:
   ```lua
   local skor = 0 -- Doğru: sadece bu kapsamda yaşar, daha hızlıdır.
   skor = 0       -- Yanlış: tüm projeyi kirleten global değişken olur.
   ```
4. **Eşit Değildir Operatörü `~=`'dir:** `!=` yerine `~=` kullanılır (`if yon ~= "sol" then`).
5. **Yalnızca `false` ve `nil` Yanlıştır:** `0` ve `""` (boş metin) Lua'da **doğru (`true`)** kabul edilir!
6. **Modül Sistemi (`require`):** Kodları dosyalara bölüp `local Snake = require("src.entities.snake")` şeklinde içe aktarırız (nokta ayracı kullanılır, `.lua` uzantısı yazılmaz).
7. **Lua 5.1 / LuaJIT Sürüm Farkı:** LÖVE 11.5 içinde **LuaJIT (Lua 5.1 uyumlu)** çalışır. İnternetteki yeni Lua 5.3/5.4 örneklerinde geçen `//` (tam sayı bölme) veya `&`/`|` (bit operatörleri) LuaJIT'te sözdizimi hatası verir; her zaman Lua 5.1 uyumlu kod yazın (`math.floor(a / b)` kullanın).

---

## 1.3 Geliştirme Ortamı Kurulumu (Adım Adım)

### Adım 1: LÖVE Kurulumu
- [love2d.org](https://love2d.org/) adresinden **kararlı sürüm LÖVE 11.5**'i indirin ve kurun.
  - *Not:* LÖVE 12.x geliştirme aşamasında olduğundan, özellikle **Android (`love-android`)** ve **iOS** derlemelerinde sorun yaşamamak için **11.5 (stable)** sürümünü kullanın.
- Kurulum sonrası Windows'ta LÖVE kurulum klasörünü (genellikle `C:\Program Files\LOVE`) sistem `PATH` değişkenine ekleyin.
- Doğrulama için terminalde (PowerShell) şunu çalıştırın:
  ```powershell
  lovec --version
  ```
  `LOVE 11.5 ...` çıktısını görmelisiniz.
  - **Önemli Windows İpucu (`love` vs `lovec`):** Windows'ta `love.exe` grafik arayüzlü (konsolsuz) bir uygulamadır; bu yüzden `love --version` veya Lua içindeki `print()` çıktıları terminalde **görünmeyebilir**. Geliştirme sırasında çıktı ve hata loglarını terminalde görmek için aynı klasörde gelen **`lovec.exe`** (`lovec .`) kullanın.

### Adım 2: Kod Editörü (VS Code) ve Eklentiler
Visual Studio Code kurun ve şu eklentileri yükleyin:
1. **Lua** (*sumneko / LuaLS*): Otomatik tamamlama, tip denetimi, hata uyarısı.
2. **Love2D Support** (*pixelbyte*) veya **Local Lua Debugger** (*tomblind*): `Alt+L` kısayolu veya F5 ile oyunu doğrudan VS Code içinden başlatma ve breakpoint (kesme noktası) ile hata ayıklama.
3. *(Opsiyonel)* **LuaLS için LÖVE API tanımları:** VS Code Lua eklentisi ayarlarında `Lua.workspace.library` içine LÖVE 11.x tip tanımlarını (ör. `love2d` addon) eklemek `love.graphics.` yazdığınızda tüm fonksiyonların otomatik tamamlanmasını sağlar.

### Adım 3: Git ve `.gitignore` Düzenlemesi
Bu depoda (repository) şu an mevcut olan `.gitignore` dosyası Visual Studio (.NET/C++) şablonudur. Lua/LÖVE ve gelecekteki mobil derlemeler için `.gitignore` dosyanıza şu kuralları eklemeniz gerekir:

```gitignore
# LÖVE paketleri ve derleme çıktıları
*.love
dist/
build/

# Mobil derleme & gizli imzalama anahtarları (ASLA Git'e yüklemeyin!)
*.apk
*.aab
*.ipa
*.keystore
*.jks
*.p12
*.mobileprovision

# Editör ve sistem dosyaları
.vscode/
.DS_Store
Thumbs.db
```

> **Güvenlik Uyarısı:** Android imzalama anahtarı (`.keystore` / `.jks`) asla Git deposuna commit edilmemelidir; güvenli bir yerde yedeklenmelidir.

### Adım 4: İlk "Çalışan Proje" Doğrulaması (Smoke Test)
Proje kök dizininde iki temel dosya oluşturarak ortamı test edeceğiz (Faz 4'e geçmeden önce):

- `conf.lua`: Pencere boyutu, başlık, dikey senkronizasyon (`vsync`) ve kullanılmayan modülleri (`t.modules.physics = false`) kapatma ayarları:
  ```lua
  function love.conf(t)
      t.identity = "advanced_snake"
      t.window.title = "Gelişmiş Yılan (Smoke Test)"
      t.window.width = 540
      t.window.height = 960
      t.window.resizable = true
      t.window.highdpi = true
      t.window.vsync = 1
      t.modules.physics = false
  end
  ```
- `main.lua`: Ekranda basit bir yeşil kare çizen ve ok tuşlarıyla hareket ettiren test kodu:
  ```lua
  local x, y, speed = 250, 460, 220

  function love.update(dt)
      if love.keyboard.isDown("right") then x = x + speed * dt end
      if love.keyboard.isDown("left")  then x = x - speed * dt end
      if love.keyboard.isDown("down")  then y = y + speed * dt end
      if love.keyboard.isDown("up")    then y = y - speed * dt end
  end

  function love.draw()
      love.graphics.setColor(0.2, 0.9, 0.4)
      love.graphics.rectangle("fill", x, y, 32, 32)
  end
  ```

Çalıştırma komutu (proje kök dizininde):
```powershell
lovec .
```

---

## Faz 1 — Bitti Tanımı (Definition of Done)

- [x] `lovec --version` komutu terminalde LÖVE 11.5 çıktısını veriyor.
- [ ] VS Code içinde Lua sözdizimi renklendirmesi ve LÖVE otomatik tamamlaması çalışıyor. *(Not: `.luarc.json`, `.vscode/extensions.json` ve `.vscode/tasks.json` hazırlandı; VS Code'da önerilen `sumneko.lua` ve `pixelbyte.pixelbyte-love2d` eklentilerini kurmanız yeterli.)*
- [x] `.gitignore` dosyası LÖVE ve mobil derleme çıktılarını (ve `.keystore` dosyalarını) dışlıyor.
- [x] `lovec .` komutu ile test penceresi hatasız açılıyor ve yeşil kare ok tuşlarıyla hareket ediyor. *(Not: LÖVE 11.5 üzerinde `lovec .` başlatma, yeşil kare çizimi, ok tuşları/WASD hareketi, çapraz normalizasyon, kenar sınırlama ve `ESC` çıkışı doğrulandı.)*
- [ ] `love.load`, `love.update(dt)`, `love.draw` farkı ve neden Box2D kullanılmayacağı netleşti.

---

**Sonraki Adım:** [Faz 2 — Oyun Tasarımı (GDD)](./02-oyun-tasarimi-ve-gdd.md)
