# Faz 3: Yazılım Mimarisi ve Proje Klasör Yapısı

Yeni başlayanların yaptığı en yaygın hata, tüm oyunu tek bir `main.lua` dosyasının içine (1000+ satır) yazmaktır. Bu yaklaşım ilk gün hızlı görünse de 2. haftada yeni özellik eklemeyi imkânsız hale getirir.

Bu fazda, projeyi en baştan **modüler, test edilebilir ve mobil uyumlu** bir mimariye oturtacağız.

---

## 3.1 Önerilen Proje Klasör Yapısı

```text
snake/
├── main.lua                 # Giriş noktası: yalnızca LÖVE callback'lerini ilgili yöneticilere iletir
├── conf.lua                 # LÖVE yapılandırması (pencere, modüller, kimlik)
├── docs/                    # Tasarım ve geliştirme dokümanları (bu klasör)
├── assets/
│   ├── fonts/               # .ttf font dosyaları (Türkçe karakter destekli)
│   ├── images/              # Sprite atlasları, ikonlar, arka planlar
│   ├── audio/
│   │   ├── sfx/             # Kısa ses efektleri (.wav / .ogg)
│   │   └── music/           # Arka plan müzikleri (.ogg)
│   └── levels/              # Harita/engel tanımları (.lua veya .json)
├── libs/                    # Harici küçük Lua kütüphaneleri (örn. json.lua)
├── src/
│   ├── config.lua           # Sabitler: ızgara boyutu, renk paleti, hız değerleri
│   ├── core/
│   │   ├── state_manager.lua # Ekranlar arası geçiş (Menu, Play, Pause, GameOver)
│   │   ├── input.lua         # Klavye + Dokunmatik (Swipe / D-Pad) soyutlama katmanı
│   │   ├── viewport.lua      # Sanal çözünürlük, ölçekleme ve Safe Area (çentik) hesabı
│   │   ├── save_manager.lua  # Yüksek skor ve ayarları kaydetme/yükleme
│   │   └── audio_manager.lua # Ses/müzik açma-kapama ve ses seviyesi yönetimi
│   ├── game/                 # SAF LUA OYUN MANTIĞI (LÖVE bağımsız -> Unit Test edilebilir!)
│   │   ├── board.lua         # Izgara haritası, duvarlar, engeller, boş hücre havuzu
│   │   ├── snake.lua         # Yılan segmentleri, yön, büyüme, kuyruk kısaltma
│   │   ├── food_spawner.lua  # Standart yem, altın yem ve power-up üretim kuralları
│   │   ├── powerups.lua      # Aktif power-up süreleri ve etkileri
│   │   └── simulation.lua    # Tüm oyun kurallarını birleştiren sabit tick motoru
│   ├── states/               # Ekranlar (Her birinin enter/exit/update/draw metodları vardır)
│   │   ├── menu_state.lua
│   │   ├── play_state.lua
│   │   ├── pause_state.lua
│   │   ├── gameover_state.lua
│   │   └── settings_state.lua
│   ├── render/               # Çizim katmanı (yalnızca görselleştirme)
│   │   ├── board_renderer.lua
│   │   ├── snake_renderer.lua # Yumuşak enterpolasyon, gözler, skin çizimi
│   │   ├── effects.lua        # Parçacıklar, ekran sarsıntısı, yüzen "+10" yazıları
│   │   └── hud.lua            # Skor, kombo, aktif power-up çubukları, D-Pad
│   └── ui/
│       └── button.lua         # Masaüstü (fare) + Mobil (dokunmatik) uyumlu buton bileşeni
└── tests/                     # Otomatik birim testleri (Faz 6)
    ├── test_snake.lua
    └── test_simulation.lua
```

> **Altın Mimari Kuralı (`src/game/` ayrımı):**
> `src/game/` klasöründeki dosyalar **hiçbir `love.*` fonksiyonunu çağırmaz** (yalnızca saf Lua). Bu sayede oyun kurallarını ekran açmadan milisaniyeler içinde otomatik testlerle doğrulayabilirsiniz.

---

## 3.2 Durum Yönetimi (State Machine)

Oyunun her anı tek bir aktif durumdadır (veya üst üste binen durum yığını — *State Stack* — kullanılır; örneğin `PlayState` altta donuk dururken üstünde `PauseState` çizilir).

```text
  [MenuState] ──(Başla)──► [PlayState] ◄──(Devam)──► [PauseState]
       ▲                        │
       │                        │ (Çarpışma / Bitiş)
       │                        ▼
  (Ana Menü) ◄────────── [GameOverState] ──(Tekrar)──► [PlayState]
```

Her durum (state) standart bir arayüze sahiptir:
- `enter(params)`: Duruma girildiğinde hazırlanacaklar.
- `exit()`: Durumdan çıkarken temizlenecekler.
- `update(dt)`: O durumun mantığı.
- `draw()`: O durumun çizimi.
- `keypressed(key)` / `touchpressed(id, x, y)` vb.

---

## 3.3 Sabit Mantık Adımı (Fixed Timestep) + Görsel Enterpolasyon

Yılan ızgarada saniyede örneğin **8 hücre** ilerliyorsa, her mantık adımı (tick) `tickDuration = 1 / 8 = 0.125` saniyedir.

```lua
-- Kavramsal akış (play_state.lua içinde — self.accumulator her yeni oyunda 0'lanır):
function PlayState:update(dt)
    if self.sim.isGameOver then return end

    -- Mobil arka plandan dönünce dev dt sıçramasını engelle (spiral of death koruması)
    dt = math.min(dt, 0.25)
    self.accumulator = self.accumulator + dt

    while self.accumulator >= self.sim:getTickDuration() do
        local tickDuration = self.sim:getTickDuration()
        self.accumulator = self.accumulator - tickDuration
        self.sim:step() -- 1 ızgara adımı ilerle (önceki konumları sakla)
        if self.sim.isGameOver then
            self.accumulator = 0
            break
        end
    end

    -- 0.0 ile 1.0 arasında ilerleme oranı (yumuşak çizim için; hız değişiminde 1'i aşmasın)
    self.alpha = math.min(self.accumulator / self.sim:getTickDuration(), 1)
end
```

**Neden bu kadar önemli?**
1. 30 FPS'te de 120 FPS'te de yılan **tam olarak aynı hızda** hareket eder.
2. `self.alpha` değeri ile `snake_renderer.lua`, yılanın başını `öncekiHücre` ile `mevcutHücre` arasında pürüzsüzce kaydırır (`lerp(prev, curr, alpha)`). Gözünüzde 60/120 FPS akıcılık oluşur ama mantık %100 kesin ızgara kurallarında kalır.

---

## 3.4 Input Buffering (180° Kendi İçine Dönme Hatasının Kesin Çözümü)

Yılan oyunlarındaki en ünlü hata şudur:
- Yılan **Sağa** gidiyor.
- Oyuncu bir tick dolmadan çok hızlı şekilde önce **Yukarı**, hemen ardından **Sola** basıyor.
- Eğer sadece "son basılan yön" tutulursa, yılanın mevcut yönü hâlâ Sağa iken "Sola" komutu reddedilir veya (daha kötüsü) yön hemen Yukarı yapılıp ardından Sola geçerse yılan **aynı hücrede kendi boynuna çarpıp ölür**!

**Çözüm: 2–3 Elemanlı Girdi Kuyruğu (Input Queue)**
1. Yeni bir yön komutu geldiğinde, kuyruk boşsa **mevcut hareket yönüne**, doluysa **kuyruktaki son komuta** göre karşılaştırılır.
2. Eğer gelen yön o yönün **zıttı** (`sol ↔ sağ`, `yukarı ↔ aşağı`) veya **aynısı** ise yok sayılır.
3. Kuyruk en fazla **2 (veya 3)** eleman tutar; böylece hızlı "Yukarı → Sol" U-dönüşü iki ardışık tick'te kusursuz çalışır, ama 5 tuş birden birikip gecikme yaratmaz.

---

## 3.5 Veri Yapıları ve Çarpışma Optimizasyonu

- **Yılan Segmentleri:** Başta `segments[1]`, kuyrukta `segments[#segments]` olacak şekilde tablo (veya büyük ızgaralarda ring buffer).
- **Doluluk Haritası (Occupancy Grid):** `grid[y][x]` hücresinde ne olduğunu tutan 2D tablo (`empty`, `snake`, `wall`, `food`, `powerup`).
  - Çarpışma kontrolü tüm segmentleri döngüyle gezmek yerine `grid[nextY][nextX]` ile **`O(1)`** sürede yapılır.
  - **Kritik Detay (Kuyruk Ucu Kuralı):** Yılan bu adımda büyümüyorsa, kuyruğun son hücresi bu tick'te boşalacaktır. Dolayısıyla yılan başı **tam o an boşalan kuyruk ucuna** güvenle girebilir! Önce kuyruk ucu serbest bırakılmalı (veya bu durum özel kontrol edilmeli), sonra çarpışma kontrolü yapılmalıdır.
- **Yem Üretimi (Food Spawning):** Rastgele `(x, y)` deneyip doluysa tekrar denemek (`while` döngüsü), harita %95 dolduğunda oyunu dondurabilir (hatta %100 dolunca **sonsuz döngüye** girer!).
  - **Doğru Yöntem:** Tüm boş hücreleri bir listede toplayıp (veya güncelleyip) `freeCells[rng(1, #freeCells)]` ile seçmek. Eğer `#freeCells == 0` ise oyuncu **oyunu kazanmıştır (Win State)**!
  - **Rastgelelik (RNG) Tuzağı:** Lua 5.1/LuaJIT'te `math.random()` başlangıçta otomatik olarak tohumlanmaz (`math.randomseed` çağrılmazsa her oyunda yemler **aynı sırayla** doğar!). `src/game/` içine dışarıdan bir `rng` fonksiyonu enjekte edin: oyun çalışırken `love.math.random` (LÖVE tarafından otomatik tohumlanır), birim testlerinde ise deterministik sabit tohumlu bir RNG verin.

---

## 3.6 Ekran Ölçekleme (Virtual Resolution) ve Mobil Safe Area

Mobil telefonlarda onlarca farklı ekran oranı vardır (`16:9`, `19.5:9`, `20:9`, katlanabilir telefonlar, tabletler).
- Oyun mantığını ve çizimini sabit bir **Sanal Çözünürlükte** (ör. `540 x 960` veya `360 x 640`) tasarlayın.
- `viewport.lua`, **güvenli alanı** (`local safeX, safeY, safeW, safeH = love.window.getSafeArea()` — kamera çentiği/notch ve alttaki sistem çubuğu hariç alan) okur ve `love.resize(w, h)` çağrıldığında ölçüleri günceller. *(LÖVE 11.x'te varsayılan `usedpiscale = true` ile `getSafeArea()`, `love.graphics.getDimensions()` ve `love.touchpressed` aynı DPI-ölçekli birimleri kullanır.)*
- Ölçekleme ve merkezleme hesabı (mutlaka `safeX, safeY` eklenerek):
  ```lua
  local scale = math.min(safeW / VIRTUAL_W, safeH / VIRTUAL_H)
  local offsetX = safeX + (safeW - VIRTUAL_W * scale) / 2
  local offsetY = safeY + (safeH - VIRTUAL_H * scale) / 2
  ```
- Dokunma koordinatlarını (`touchpressed(id, x, y)`) ters dönüşümle (`vx = (x - offsetX) / scale`, `vy = (y - offsetY) / scale`) sanal koordinata çevirir. Böylece butonlar her telefonda çentiğe çarpmadan tam dokunulan yerde çalışır.

---

## 3.7 Kalıcı Kayıt Sistemi (`love.filesystem`)

LÖVE, `love.filesystem` ile her platformda (Windows `AppData`, Android dahili depolama, iOS Documents) güvenli bir kayıt dizini sağlar.
- `conf.lua` içinde `t.identity = "advanced_snake"` tanımlanır.
- Kaydedilecek veriler: `highScores` (mod bazlı), `settings` (ses, müzik, titreşim, kontrol tipi), `unlockedSkins`, `saveVersion = 1`.
- **Dayanıklılık:** Okuma işlemi mutlaka `pcall` ile sarılmalı; kayıt dosyası bozuksa veya ilk açılışsa oyun çökmek yerine varsayılan değerlerle başlamalıdır.

---

## Faz 3 — Bitti Tanımı (Definition of Done)

- [x] Klasör yapısı oluşturuldu ve `src/game/` ile `src/render/` ayrımı netleşti.
- [x] `conf.lua` içinde `t.identity`, `t.modules.physics = false` ve temel pencere ayarları yapıldı.
- [x] `StateManager`, `Viewport` (ölçekleme + Safe Area) ve `Input` (klavye + dokunmatik) iskeletleri hazır.
- [x] Input Queue (2-3 elemanlı yön tamponu) ve Fixed Timestep mantığı tasarlandı.
- [x] Bozuk kayıt dosyasında çökmeyen `save_manager` şeması belirlendi.

---

**Sonraki Adım:** [Faz 4 — Çekirdek Mekanikler ve Adım Adım Geliştirme Planı](./04-cekirdek-mekanikler-ve-gelistirme-adimlari.md)
