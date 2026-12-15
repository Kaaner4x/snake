# Gelişmiş 2D Yılan (Advanced Snake) — Kesinleştirilmiş Oyun Tasarım Dokümanı (GDD)

> **Durum:** Kesinleştirildi (Faz 2 Çıktısı)
> **Hedef Teknoloji:** Lua (LuaJIT / Lua 5.1) + LÖVE 11.5
> **Hedef Platformlar:** Masaüstü (Windows / Linux / macOS) ve Mobil (V1.0 Android, V2.0 iOS)
> **Tek Gerçeklik Kaynağı (Sabitler):** [`src/config.lua`](../src/config.lua)

Bu doküman, [`02-oyun-tasarimi-ve-gdd.md`](./02-oyun-tasarimi-ve-gdd.md) rehberinde önerilen tasarım kararlarını **bu proje için kesinleştirir**. Faz 3 (Mimari) ve Faz 4 (Geliştirme) sürecinde tüm kod ve testler bu belgedeki kuralları ve `src/config.lua` sabitlerini esas alır.

---

## 1. Oyun Kimliği ve Tasarım Sütunları

- **Proje Kimliği (`t.identity`):** `advanced_snake`
- **Tür:** Modern 2D Arcade / Stratejik Yılan
- **3 Temel Tasarım Sütunu:**
  1. **Tek Elle Kusursuz Kontrol:** Mobilde dikey (Portrait) yerleşim; hem Swipe hem D-Pad desteği, 180° kendi boynuna çarpma hatasını engelleyen Input Queue.
  2. **Kesin Mantık, Akıcı Görünüm:** Arka planda `O(1)` kesin ızgara kuralları; ekranda `lerp` enterpolasyonu ile 60/120 FPS modern animasyon.
  3. **Risk-Ödül Döngüsü:** Kombo zamanlayıcısı, artan hız eğrisi ve stratejik power-up'lar sayesinde her hamlede karar derinliği.

---

## 2. Kesinleştirilmiş Çekirdek Kararlar

| Alan | Kesin Karar | Gerekçe |
| :--- | :--- | :--- |
| **Hareket Modeli** | **Izgara (Grid) + Yumuşak Görsel Enterpolasyon (`lerp`)** | Kesin hücre çarpışması, mobil kontrol kolaylığı ve ilk oyun için düşük mimari risk. |
| **Fizik Motoru** | **Yok (`t.modules.physics = false`)** | Yılan oyunu için Box2D gereksiz karmaşıklık ve hata kaynağıdır. |
| **Ekran Yönelimi** | **Dikey (Portrait — 9:16)** | Mobilde tek elle oynanabilirlik standardı; masaüstünde aynı oranla pencere açılır. |
| **Sanal Çözünürlük** | **`540 x 960` px** | `conf.lua` ile birebir uyumlu; `32px` hücreye tam bölünür. |
| **Izgara Boyutu** | **`15` sütun x `21` satır (`315` hücre)** | Yatay ve dikeyde mobilde parmak/göz okunabilirliği için ideal oran. |
| **Hücre Boyutu** | **`32 x 32` px** | `15 x 32 = 480px` genişlik, `21 x 32 = 672px` yükseklik. |

### Ekran Yerleşim Geometrisi (`540 x 960` Sanal Birim)

```text
+------------------------------------------+  y = 0
|               ÜST HUD                    |  yükseklik: 120 px (y: 0..119)
|  Skor | Kombo Çubuğu | Power-Up | Pause  |  (Üst Safe Area boşluğu dahil)
+---+----------------------------------+---+  y = 120
|   |                                  |   |
|30 |         OYUN ALANI (BOARD)       |30 |  boyut: 480 x 672 px
|px |         15 x 21 hücre (32px)     |px |  x: 30..509, y: 120..791
|   |                                  |   |
+---+----------------------------------+---+  y = 792
|            ALT KONTROL ALANI             |  yükseklik: 168 px (y: 792..959)
|     D-Pad veya Başparmak Swipe Alanı     |  (Alt Safe Area boşluğu dahil)
+------------------------------------------+  y = 960
```

- **Yatay Kontrol:** `30 (sol) + 480 (board) + 30 (sağ) = 540 px`
- **Dikey Kontrol:** `120 (HUD) + 672 (board) + 168 (kontroller) = 960 px`

---

## 3. Yılan, Hareket ve Çarpışma Kuralları

### 3.1 Başlangıç Durumu
- **Başlangıç Uzunluğu:** `3` segment (1 baş + 2 gövde).
- **Minimum Uzunluk:** `3` segment (hiçbir mekanik yılanı `3` segmentin altına düşüremez).
- **Başlangıç Konumu (1-tabanlı ızgara koordinatı):**
  - Baş: `(8, 11)` (15 sütunun ve 21 satırın tam merkezi)
  - Gövde: `(7, 11)`, `(6, 11)`
- **Başlangıç Yönü:** `"right"` (`dx = 1, dy = 0`).
- **Başlangıç Güvenlik Koridoru:** `(6, 11)` ile `(11, 11)` arasındaki hücrelere (yılan gövdesi + önündeki 3 hücre) harita engeli konulamaz.

### 3.2 Sabit Mantık Adımı (Fixed Timestep) ve Girdi Kuyruğu (Input Queue)
- **Maksimum `dt` Sınırı:** `0.25` saniye (mobil arka plandan dönüşte ışınlanma / spiral of death koruması).
- **Input Queue Kapasitesi:** Maksimum `2` bekleyen yön komutu.
- **Yön Filtreleme Kuralları:**
  - Referans yön = kuyruk boş değilse kuyruktaki **son** yön, boşsa yılanın **mevcut** yönü.
  - Gelen yön referans yön ile **aynı** veya **180° zıt** ise yok sayılır.
  - Kuyruk doluysa (`>= 2`) yeni girdi yok sayılır.
  - Her mantık adımında (`step()`) kuyruktan en fazla `1` yön çekilir.

### 3.3 Çarpışma ve Kazanma Kuralları
1. **Dış Duvar Çarpışması:**
   - Normal durumda: `col < 1` veya `col > 15` veya `row < 1` veya `row > 21` → **Game Over**.
   - `ghost` (Hayalet) aktifken: Karşı kenardan **wrap-around** (ör. `col = 16 → 1`, `row = 0 → 21`). Wrap-around gerçekleşen adımda görsel enterpolasyon (`lerp`) atlanır (doğrudan yeni kenara oturur; yılan başı haritayı ters yönde uçarak geçmez).
2. **Harita Engeli Çarpışması:**
   - Normal durumda: Engel hücresine giriş → **Game Over**.
   - `ghost` aktifken: Engel içinden zarar görmeden geçiş.
3. **Kendi Gövdesine Çarpışma (Kuyruk Ucu Kuralı):**
   - `pendingGrowth == 0` ise o tick'te kuyruk ucu boşalır; baş tam o boşalan kuyruk ucuna girerse **çarpışma olmaz (hayatta kalır)**.
   - `pendingGrowth > 0` ise kuyruk ucu boşalmaz; baş kuyruk ucuna girerse **Game Over** (normal modda).
   - `ghost` aktifken: Kendi gövdesinden zarar görmeden geçiş.
4. **Kazanma Durumu (`won = true`):**
   - Haritada ulaşılabilir boş hücre kalmadığında (tüm oynanabilir hücreler yılanla dolduğunda) yeni yem üretilmez; oyun sonsuz döngüye girmeden **zaferle (`won = true`)** sonlanır.

---

## 4. Hız Eğrisi (Dinamik Zorluk) ve Puanlama

### 4.1 Hız Eğrisi
- **Başlangıç Hızı:** `6.5` hücre/sn (`tickDuration ≈ 0.1538` sn)
- **Artış Koşulu:** Her `5` standart yem yenildiğinde hız `+0.5` hücre/sn artar. (`golden_food` bu sayacı artırmaz.)
- **Maksimum Hız Tavanı:** `13.0` hücre/sn (`minTickDuration ≈ 0.0769` sn — bu değerin altına inilmez).
- **Formül:**
  ```text
  speedLevel   = floor(standardFoodEaten / 5)
  baseSpeed    = min(6.5 + speedLevel * 0.5, 13.0)
  effectiveSpd = slowActive ? (baseSpeed * 0.60) : baseSpeed
  tickDuration = 1 / effectiveSpd
  ```

### 4.2 Puanlama ve Kombo Sistemi
- **Kombo Penceresi:** `4.0` saniye (Arcade modda aktif; Klasik modda kapalı). Tüm süre sayaçları (`comboTimer`, power-up süreleri, harita ömrü) `PauseState`'te duraklar.
- **Kombo Hesaplama Sırası:**
  - İlk yem yenildiğinde (`comboTimer == 0`): `comboMultiplier = 1` ile puan hesaplanır ve `comboTimer = 4.0` sn başlatılır.
  - `comboTimer > 0` iken yeni bir yem (standart veya altın) yenirse: önce `comboMultiplier = min(comboMultiplier + 1, 5)` güncellenir, ardından güncel çarpanla puan hesaplanır ve `comboTimer = 4.0` sn yenilenir.
  - `comboTimer` sıfıra düştüğünde `comboMultiplier = 1` olur.
- **Puan Formülü:**
  ```text
  earnedScore = basePoints * comboMultiplier * scoreMultiplier
  ```
  - `basePoints`: Standart yem `10`, Altın yem `50`.
  - `comboMultiplier`: Klasik modda sabit `1`; Arcade modda `1..5`.
  - `scoreMultiplier`: Normalde `1`; `double_score` aktifken `2`.

---

## 5. Özel Yemler ve Power-Up Kataloğu (V1.0 — İlk 5 Öğe)

Haritada aynı anda en fazla **1 standart yem** ve en fazla **1 bonus/power-up öğesi** bulunur. Tüm öğeler yalnızca boş (yılansız, engelsiz, yemsiz) hücrelerde doğar.

| ID | Ad | Tip | Ağırlık | Etki | Süre / Harita Ömrü | Uyarı Süresi | Doğma Koşulu & Özel Kural |
| :--- | :--- | :--- | :-: | :--- | :--- | :--- | :--- |
| `golden_food` | **Altın Yem** | Bonus Yem | `35` | `+50` taban puan, `+1` büyüme, komboyu yeniler/artırır (`standardFoodEaten` artırmaz) | Haritada `6.0` sn kalır (alınmazsa kaybolur) | Son `1.5` sn yanıp söner | Bonus havuzunda en yüksek ağırlıklı öğe. |
| `ghost` | **Hayalet Modu** | Süreli Power-Up | `20` | Duvar (wrap-around), engel ve kendi gövdesinden geçiş | `5.0` sn aktif / haritada `8.0` sn | Son `1.5` sn yanıp söner | Bonus havuzundan doğar. **Süre Bitişi Uç Durumu:** Süre bittiğinde baş engel/gövde üstündeyse `ghostGrace` devreye girer (tüm hayalet çarpışma/wrap-around koruması sürer); baş ilk güvenli hücreye çıkınca kapanır (maks. `3` tick tavanı; 3 tick sonunda hâlâ engel/gövde üstündeyse Game Over). |
| `slow` | **Yavaşlatma (Slow-Mo)** | Süreli Power-Up | `20` | Efektif oyun hızını `%40` azaltır (`x0.60`) | `6.0` sn aktif / haritada `8.0` sn | Son `1.5` sn yanıp söner | Bonus havuzundan doğar. |
| `double_score` | **2x Çarpan** | Süreli Power-Up | `15` | Kazanılan tüm puanları `2x` çarpar | `8.0` sn aktif / haritada `8.0` sn | Son `1.5` sn yanıp söner | Bonus havuzundan doğar. |
| `shrink` | **Makas (Kısaltma)** | Anlık Power-Up | `10` | Kuyruktan en fazla `3` segment keser | Anlık / haritada `8.0` sn | — | Yalnızca yılan uzunluğu `>= 6` iken havuza dahil edilir. Uzunluğu asla `minLength = 3` altına düşürmez (`removed = min(3, len - 3)`). |

### Power-Up Doğma, Çakışma ve Yenileme Kuralları
- **Doğma Sıklığı ve Havuz Seçimi:** Arcade modda her `4–6` standart yemde bir (sonraki eşik `rng(4, 6)` ile belirlenir) uygun öğeler arasından `src/config.lua`'daki `POWERUPS.ITEM_ORDER` sırasıyla ağırlıklı rastgele seçim yapılır. Yılan uzunluğu `< 6` ise `shrink` havuzdan çıkarılır ve kalan ağırlıklar üzerinden seçim yapılır.
- **Harita Yuvası Doluysa (`MAX_ACTIVE_ON_BOARD = 1`):** Eşik dolduğunda haritada hâlâ aktif bir bonus/power-up öğesi varsa yeni öğe doğurulmaz; mevcut öğe alındıktan veya süresi dolup kaybolduktan sonra yenilen ilk standart yemde doğma tetiklenir ve sonraki eşik yeniden `rng(4, 6)` olarak planlanır.
- **Aynı Power-Up Tekrar Alınırsa:** Süre üst üste eklenmez (stack yok), **tam süresine sıfırlanır (refresh)**.
- **Farklı Power-Up'lar:** Aynı anda aktif olabilir (ör. `ghost` + `slow` + `double_score` birlikte çalışabilir).
- **Harita Ömrü:** Haritada doğan tüm bonus/power-up öğeleri alınmazsa `8.0` sn (Altın Yem için `6.0` sn) sonra kaybolur.

---

## 6. Oyun Modları ve Haritalar

### 6.1 Oyun Modları (V1.0)
1. **`classic` (Klasik Mod):** Duvar çarpışması açık, harita sabit `open` (engelsiz), power-up kapalı, kombo kapalı. Saf skor yarışı.
2. **`arcade` (Gelişmiş / Arcade Mod — Varsayılan Ana Mod):** 5 özel yem/power-up aktif, kombo sistemi aktif, 4 harita seçilebilir, dinamik hız eğrisi aktif.

### 6.2 V1.0 Harita Düzenleri (4 Adet)
1. **`open` (Açık Alan):** Engel yok (`0` engel hücresi).
2. **`box` (Köşe Blokları):** 4 köşede simetrik küçük L-blokları.
3. **`corridors` (Koridorlar):** Üst ve alt yarıda yatay geçitli paralel engeller.
4. **`cross` (Aralıklı Haç):** Merkez güvenlik koridoru açık bırakılmış 4 kollu taktiksel düzen.

**Harita Doğrulama Kuralı:** Tüm haritalarda başlangıç güvenlik koridoru `(6..11, 11)` boş olmalıdır ve tüm boş hücreler tek bir bağlı bileşen oluşturmalıdır (yemin ulaşılamaz kapalı kutuda doğması engellenir).

---

## 7. Kontroller ve Ekran Akışı (State Flow)

### 7.1 Kontrol Şemaları
- **Masaüstü:** `WASD` veya Ok Tuşları (yön), `P` veya `ESC` (duraklat / devam), `Enter` / `Space` (menü onayı).
- **Mobil (Ayarlardan Seçilebilir):**
  - **`swipe` (Varsayılan):** `30` sanal piksel eşik mesafesi, tek aktif `touchId` takibi (multi-touch karışıklığı yok).
  - **`dpad`:** Alt kontrol alanında (`y: 792..959`) 4 yönlü büyük dokunma butonları.
- **Yaşam Döngüsü:** `love.focus(false)` (uygulama arka plana alındığında) `PlayState` otomatik olarak `PauseState`'e geçer.

### 7.2 Ekran Akışı
```text
MenuState ──► PlayState ◄──► PauseState
    ▲             │
    │             ▼
    ├────── GameOverState ──► PlayState (Temiz Sıfırlama)
    │
    └──► SettingsState (Ses, Müzik, Titreşim, Kontrol Modu)
```

---

## 8. Görsel Yön ve Renk Paleti

- **Tema:** Koyu modern arcade (yüksek kontrast, uzun oyunda göz yormayan koyu zemin, canlı öğeler).
- **Erişilebilirlik:** Power-up'lar yalnızca renkle değil, farklı simge/şekil ile de ayrışır.
- **Temel Palet (`src/config.lua` ile birebir senkron — 15 renk):**
  - Arka plan (`BACKGROUND`): Koyu lacivert-gri (`#141923`)
  - Izgara zemin (`BOARD_TILE_A` / `BOARD_TILE_B`): Alternatif satranç tonları (`#1B2230` / `#1F2737`)
  - Izgara çerçevesi (`BOARD_BORDER`): Koyu çelik mavisi (`#3B4A65`)
  - Harita engeli (`OBSTACLE`): Kurşuni gri (`#64748B`)
  - Yılan başı / gövdesi (`SNAKE_HEAD` / `SNAKE_BODY`): Canlı zümrüt yeşili (`#34D399` / `#10B981`)
  - Standart yem (`FOOD_STANDARD`): Parlak mercan kırmızı (`#F43F5E`)
  - Altın yem (`FOOD_GOLDEN`): Altın sarısı (`#FBBF24`)
  - Ghost (`POWERUP_GHOST`): Buz mavisi / yarı saydam (`#38BDF8`)
  - Slow-Mo (`POWERUP_SLOW`): Mor (`#A78BFA`)
  - 2x Çarpan (`POWERUP_DOUBLE`): Turuncu (`#FB923C`)
  - Makas (`POWERUP_SHRINK`): Pembe-eflatun (`#F472B6`)
  - Birincil / ikincil metin (`TEXT_PRIMARY` / `TEXT_MUTED`): Açık buz beyazı (`#F1F5F9`) / mat gri-mavi (`#94A3B8`)

---

## 9. Kesin Kapsam Sınırları (MVP → V1.0 → V2.0)

Scope Creep'i (kapsam kaymasını) önlemek için özellikler aşağıdaki 3 sürüme kesin olarak ayrılmıştır:

### MVP (Sürüm 0.1) — Önce Bu Bitecek
- `15 x 21` ızgara hareketi + Fixed Timestep + Input Queue (180° dönüş korumalı).
- Standart yem üretimi (boş hücre havuzu + kazanma durumu).
- Büyüme, duvar çarpışması, kendi gövdesine çarpışma (kuyruk ucu kuralı dahil).
- Skor ve kalıcı yüksek skor.
- `MenuState`, `PlayState`, `PauseState`, `GameOverState` (temiz yeniden başlatma).
- Placeholder renkli dikdörtgen çizimi.

### V1.0 (İlk Yayın — "Gelişmiş 2D Yılan")
- Yumuşak görsel enterpolasyon (`alpha`), yılan gözleri/animasyonu, parçacıklar, screen shake, floating text.
- 5 özel yem/power-up (`golden_food`, `ghost`, `slow`, `double_score`, `shrink`) + kombo sistemi + dinamik hız eğrisi.
- 2 oyun modu (`classic`, `arcade`) ve 4 harita (`open`, `box`, `corridors`, `cross`).
- Türkçe `.ttf` font, ses efektleri (`static`), müzik (`stream` `.ogg`), mobil titreşim.
- `SettingsState` + kalıcı kayıt (`save_manager.lua`).
- Mobil Swipe + D-Pad + Safe Area desteği.
- 10 kritik uç durum birim testi + bellek/FPS doğrulaması.
- Masaüstü (`game.love`) + Android imzalı `.aab` (Google Play Kapalı Test / itch.io).

### V2.0 (Sonra — Kesinlikle V1.0 Kapsamı Dışında)
- Zehirli / çürük yem ve ters kontrol mekaniği.
- Portallar (Mavi ↔ Turuncu ışınlanma hücreleri) ve hareketli engeller.
- Bölüm (Campaign) modu ve görev sistemi.
- Skin / tema mağazası ve oyun içi para birimi.
- Başarımlar (Achievements) ve çevrimiçi liderlik tablosu.
- iOS (App Store) yayını ve çoklu dil (TR/EN) desteği.
