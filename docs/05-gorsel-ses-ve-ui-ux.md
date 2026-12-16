# Faz 5: Görsel Varlıklar (Assets), Ses ve Mobil/Masaüstü UI-UX

İlk oyununuzda "çizim yapamıyorum" diye tıkanmanıza gerek yok. Tutarlı, sade ve okunaklı bir görsel stil; karmaşık ama uyumsuz grafiklerden her zaman daha kaliteli görünür.

---

## 5.1 Görsel Stil ve Asset Üretimi

Başlangıç için 3 pratik seçenekten birini seçin:

| Yaklaşım | Araçlar | Avantaj / Dezavantaj |
| :--- | :--- | :--- |
| **1. Minimalist / Neon Geometrik (ÖNERİLEN)** | Doğrudan LÖVE `love.graphics` (yuvarlatılmış dikdörtgenler, daireler, ışık/parlama) + basit ikonlar | Sıfır dış bağımlılık, keskin yüksek DPI görünüm, kolay skin/renk teması değiştirme. |
| **2. Piksel Art** | **LibreSprite** (ücretsiz) veya **Aseprite** (ücretli) | Retro ve sevilen stil; `love.graphics.setDefaultFilter("nearest", "nearest")` ayarı gerektirir. |
| **3. Hazır Ücretsiz Asset Paketleri** | [Kenney.nl](https://kenney.nl/) (CC0), [OpenGameArt.org](https://opengameart.org/) | Çok hızlı başlangıç. **Lisans kuralına dikkat:** `CC0` tamamen serbesttir; `CC-BY` ise oyunun "Hakkında / Credits" ekranında sanatçıya atıf gerektirir. |

### Mobil GPU Performansı: Sprite Atlas ve `SpriteBatch`
- Eğer görseller (sprite) kullanıyorsanız, 30 ayrı küçük `.png` dosyası yerine tek bir **Sprite Atlas (Spritesheet)** üzerinde toplayın.
- Izgaradaki 300+ zemin karesini veya uzun yılan gövdesini her karede tek tek `love.graphics.draw()` ile çizmek yerine **`love.graphics.newSpriteBatch`** kullanın. Bu, mobil GPU'ya giden çizim çağrılarını (draw calls) 300'den **1'e** düşürür ve ısınmayı/pil tüketimini ciddi ölçüde azaltır.

---

## 5.2 Ses Efektleri (SFX) ve Müzik

### Ücretsiz Ses Üretim Araçları
- **SFX (Yem, Kombo, Çarpışma, Buton):** [jsfxr](https://sfxr.me/) veya **ChipTone** ile 5 dakikada retro/arcade sesler üretebilirsiniz.
- **Müzik:** [FreeSound.org](https://freesound.org/) (CC0 filtresiyle), [Incompetech](https://incompetech.com/) veya döngüsel (loopable) basit synth müzikler.

### LÖVE Ses Kuralları (Önemli!)
1. **Format Seçimi:**
   - **`.ogg` (Ogg Vorbis):** Müzik ve uzun sesler için idealdir (hem Android hem iOS'ta LÖVE tarafından sorunsuz desteklenir, dosya boyutu küçüktür).
   - **`.wav`:** Çok kısa (0.1–0.5 sn) ses efektleri için gecikmesiz çalışır.
   - *Kaçının:* `.mp3` bazı durumlarda döngü (loop) başında/sonunda küçük sessizlik boşluğu bırakabilir; `.ogg` tercih edin.
2. **`static` vs `stream` Farkı:**
   ```lua
   -- Kısa SFX: RAM'e yüklenir, gecikmesiz ve üst üste çalınabilir
   local eatSfx = love.audio.newSource("assets/audio/sfx/eat.wav", "static")

   -- Arka plan müziği: Diskten akışla okunur, RAM harcamaz
   local bgm = love.audio.newSource("assets/audio/music/theme.ogg", "stream")
   bgm:setLooping(true)
   ```
3. **Aynı Sesi Üst Üste Çalma ve Pitch:** Hızlı ardışık yem yenildiğinde sesin kesilmemesi ve kombo tonunun ana kaynağı bozmaması için kısa bir kopya (`local s = eatSfx:clone(); s:setPitch(1 + combo * 0.08); s:play()`) kullanın. *Not:* OpenAL aynı anda çalınabilecek aktif ses sayısında üst sınıra sahiptir (genellikle 64); çok sık tetiklenen seslerde sınırsız `clone()` yerine küçük bir ses havuzu (ör. 4–6 önceden klonlanmış kaynak) kullanmak mobilde daha güvenlidir.

---

## 5.3 Yazı Tipleri (Font) ve Türkçe Karakter Desteği

LÖVE'nin varsayılan yerleşik fontu (`Vera`) bazı Türkçe karakterlerde (`ğ, ş, ı, İ`) eksik veya uyumsuz görünebilir.
- Google Fonts üzerinden **Latin-Extended** destekli ücretsiz (OFL lisanslı) bir `.ttf` font indirin (ör. *Fredoka*, *Rubik*, *Nunito*, *Press Start 2P* — Türkçe karakterlerini kontrol ederek).
- `assets/fonts/` içine koyup `love.graphics.newFont("assets/fonts/rubik-bold.ttf", 24)` ile yükleyin.
- **Performans Kuralı:** `newFont` işlemini **asla** `love.draw` içinde çağırmayın; `love.load` içinde bir kez oluşturup saklayın.

---

## 5.4 Mobil UI/UX Tasarım Kuralları

Masaüstünde harika görünen bir arayüz, telefonda başparmakla kullanılamaz hale gelebilir. Şu kuralları mutlaka uygulayın:

### 1. Dokunmatik Kontrol Seçenekleri (Oyuncuya Seçim Verin)
Mobil yılan oyunlarında oyuncular ikiye ayrılır; ayarlarda en az 2 seçenek sunmak memnuniyeti çok artırır:
- **Swipe (Kaydırma — Varsayılan):** Ekranın herhangi bir yerinde parmağı `25–35px` (sanal birim) kaydırınca yön değişir. Parmağı kaldırmadan ardışık yön değiştirmeye (continuous swipe) izin verilirse çok akıcı hissedilir.
- **Ekran Altı D-Pad (Yön Tuşları):** Ekranın alt bölümünde, oyun alanını kapatmayan yarı saydam büyük yön butonları.

### 2. Ergonomi ve Dokunma Alanları
- **Minimum Buton Boyutu:** Mobil standartlara göre tıklanabilir butonlar en az **44–48 dp** (yaklaşık 9–10 mm) olmalıdır. Küçük "X" veya "Duraklat" ikonlarının görünür boyutu küçük olsa bile tıklama alanı (hitbox) geniş tutulmalıdır.
- **Güvenli Alan (Safe Area / Notch):** Modern telefonların üstünde kamera çentiği (notch / Dynamic Island), altında ise sistem ana ekran çizgisi vardır. `love.window.getSafeArea()` fonksiyonundan dönen `(x, y, w, h)` alanının **dışına hiçbir buton veya skor metni koymayın**.

### 3. Görsel Hiyerarşi ve Okunabilirlik
- **Kontrast:** Arka plan koyu ve düşük doygunluklu (ör. koyu lacivert/kömür grisi `#111827`), yılan ve yem ise parlak ve yüksek kontrastlı olmalıdır. Oyuncu yarım saniyede yılanın başını, yemi ve engelleri ayırt edebilmelidir.
- **Renk Körlüğü Düşüncesi:** Özel yemler ve tehlikeli engeller **yalnızca renkle değil, şekil/ikonla da** ayırt edilmelidir (ör. standart yem daire, altın yem yıldız, yavaşlatma kum saati, zehir kuru kafa/üçgen).

---

## Faz 5 — Bitti Tanımı (Definition of Done)

- [x] Tutarlı renk paleti ve görsel stil belirlendi; tüm kullanılan harici asset'lerin lisansları (CC0 / CC-BY) kaydedildi. *(Bkz. `assets/LICENSES.md` ve `src/config.lua`)*
- [x] Türkçe karakterleri eksiksiz gösteren `.ttf` font projeye eklendi. *(`assets/fonts/cascadia_mono.ttf`, `src/core/font_manager.lua`)*
- [x] Ses efektleri (`static`) ve müzik (`stream`, `.ogg`) ses ayarlarına bağlı şekilde çalışıyor. *(`assets/audio/sfx/*.wav` havuzlu `static` + `assets/audio/music/bgm.ogg` `stream`)*
- [x] Hem **Swipe** hem **D-Pad** kontrol modu mevcut ve ayarlardan değiştirilebiliyor.
- [x] Tüm UI elemanları `Safe Area` içinde kalıyor ve mobil parmak boyutuna uygun. *(Tüm butonlar >= 46px, otomatik testlerle doğrulandı)*

---

**Sonraki Adım:** [Faz 6 — Test, Hata Ayıklama ve Performans Optimizasyonu](./06-test-hata-ayiklama-ve-optimizasyon.md)
