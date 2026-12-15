# Faz 4: Adım Adım Geliştirme Planı (MVP'den Gelişmiş Sürüme)

Bu doküman, kod yazmaya başladığınızda **hangi sırayla, neyi kodlayacağınızı** gösterir. Her adım, bir önceki adım tamamen çalışır hale geldikten sonra başlar.

---

## Aşama A: MVP (Minimum Oynanabilir Ürün — Sürüm 0.1)

Bu 4 adım bittiğinde elinizde baştan sona oynanan, hatasız bir temel yılan oyunu olur.

### Adım 1: Pencere, Viewport, Izgara ve Temel Hareket
- **Yapılacaklar:**
  - `conf.lua`: Dikey pencere (`540 x 960`), `t.window.resizable = true`, `t.window.highdpi = true`, `t.modules.physics = false`.
  - `src/core/viewport.lua`: Sanal çözünürlük ölçekleme ve ekran merkezleme.
  - `src/game/board.lua`: `15 x 21` ızgara tanımı.
  - `src/game/snake.lua`: Başlangıçta 3 segmentli yılan; her sabit tick'te 1 hücre ileri hareket.
  - `src/render/board_renderer.lua` & `snake_renderer.lua`: Şimdilik basit renkli dikdörtgenlerle (placeholder) çizim.
- **Doğrulama:** Pencereyi sürükleyip boyutunu değiştirdiğinizde ızgara bozulmadan ölçekleniyor; yılan sabit hızda ilerliyor.

### Adım 2: Input Soyutlaması ve Girdi Kuyruğu (Input Queue)
- **Yapılacaklar:**
  - `src/core/input.lua`: Klavye (`WASD` + Ok tuşları) ve dokunmatik kaydırma (`Swipe`: `touchpressed` → `touchmoved`/`touchreleased` eşik mesafe kontrolü, ör. `30px` sanal birim) aynı olayları üretir: `"up"`, `"down"`, `"left"`, `"right"`.
  - `src/game/snake.lua`: 2–3 elemanlı yön kuyruğu; zıt yön ve tekrar yön filtresi.
- **Doğrulama:** Bir tick dolmadan hızla `Yukarı + Sol` bastığınızda yılan kendi içine girip ölmüyor, temiz bir U-dönüşü yapıyor.

### Adım 3: Yem Üretimi, Büyüme, Çarpışma ve Skor
- **Yapılacaklar:**
  - `src/game/food_spawner.lua`: Boş hücre havuzundan rastgele yem üretimi; boş hücre kalmadığında `won = true` durumu.
  - Yılan yem hücresine girdiğinde `pendingGrowth = pendingGrowth + 1`, skor artışı, yeni yem üretimi.
  - Duvar çarpışması (veya wrap-around seçeneği) ve kendi gövdesine çarpışma (kuyruk ucunun aynı tick'te boşalma kuralı dahil!).
- **Doğrulama:** Yılan yemi yiyince tam 1 birim uzuyor; kendi kuyruğunun tam ucunu takip ederken haksız yere ölmüyor; duvara veya gövdeye çarpınca `gameOver` tetikleniyor.

### Adım 4: Ekranlar (State Machine) ve Temiz Yeniden Başlatma
- **Yapılacaklar:**
  - `MenuState`: Oyun başlığı, "Oyna" butonu, yüksek skor.
  - `PlayState`: Oyun alanı + üstte HUD (Skor, Yüksek Skor, Duraklat butonu).
  - `PauseState`: "Devam Et", "Yeniden Başlat", "Ana Menü".
  - `GameOverState`: "Skor", "Yeni Rekor!" göstergesi, "Tekrar Oyna".
  - **Önemli:** Yeniden başlatıldığında tüm durum (input kuyruğu, accumulator, aktif power-up'lar, kombo sayacı) eksiksiz sıfırlanmalı.
- **Doğrulama:** Menü → Oyna → Duraklat → Devam → Ölüm → Tekrar Oyna döngüsü 10 kez üst üste hatasız çalışıyor.

---

## Aşama B: "Gelişmiş 2D Yılan" Özellikleri (Sürüm 0.5 → 1.0)

### Adım 5: Gelişmiş Mekanikler (Power-Up, Kombo, Engeller)
- **Yapılacaklar:**
  - **Kombo Sistemi:** Yem yedikten sonra başlayan `comboTimer` (ör. 4 sn). Süre dolmadan yeni yem yenirse çarpan artar (`x1..x5`). HUD'da küçülen bir kombo çubuğu gösterilir.
  - **Power-Up Sistemi (`src/game/powerups.lua`):**
    - `ghost` (duvar & gövde geçişi, 5 sn),
    - `slow` (hız %40 düşer, 6 sn),
    - `double_score` (2x puan, 8 sn),
    - `shrink` (kuyruktan 3 segment kısaltır, anlık),
    - `golden_food` (süreli bonus yem, +50 puan).
  - **Dinamik Zorluk:** Her `N` yemde (ör. 5 yemde) `tickDuration` hafifçe kısalır ama minimum bir taban değerinin (ör. `0.075 sn`) altına inmez.
  - **Harita / Engel Sistemi (`assets/levels/`):** Başlangıçta 3–5 farklı engel düzeni (Açık Alan, Kutu, Koridorlar, Haç). Engellerin yılanın başlangıç yolunu kapatmaması ve yemin kapalı/ulaşılamaz bir kutu içinde doğmaması kuralı eklenir.

### Adım 6: Görsel ve İşitsel Cilalama ("Game Feel / Juice")
Bir oyunu "öğrenci ödevi" görünümünden çıkarıp "profesyonel oyun" hissine taşıyan aşama burasıdır:
- **Yumuşak Hareket Enterpolasyonu (`alpha`):** Yılan başı ve kuyruk ucu `lerp` ile pürüzsüz kayar; gövde köşeleri yuvarlatılmış çizilir.
- **Canlı Yılan Detayları:** Hareket yönüne bakan gözler, yeme yaklaşınca açılan ağız veya küçük dil animasyonu, Hayalet modunda yarı saydam parlama, süre bitmek üzereyken yanıp sönme uyarısı.
- **Parçacık Efektleri (`love.graphics.newParticleSystem`):** Yem yenildiğinde renkli parçacık patlaması, power-up alındığında halka dalgası, çarpışmada kıvılcım.
- **Ekran Sarsıntısı (Screen Shake):** Çarpışma veya büyük kombo anında 0.15–0.25 sn hafif kamera titremesi.
- **Yüzen Metinler (Floating Text):** Yem yenilen hücrede yukarı süzülüp kaybolan `+20`, `x3 KOMBO!`, `HAYALET!` yazıları.
- **Ses ve Dokunsal Geri Bildirim:**
  - Yem yeme sesi (kombo arttıkça `source:setPitch(1 + combo * 0.08)` ile tonun yükselmesi müthiş bir ödül hissi verir!).
  - Power-up, buton tıklama, çarpışma sesleri ve hafif arka plan müziği.
  - Mobilde yem yeme / çarpışma anında kısa titreşim: `love.system.vibrate(0.03)` (ayarlarda kapatılabilir olmalı).

### Adım 7: Kalıcı Kayıt, Ayarlar ve Çoklu Kontrol
- **Yapılacaklar:**
  - `save_manager.lua`: Yüksek skorlar, seçili harita, seçili skin, ses/müzik/titreşim açık-kapalı durumu, kontrol modu (`Swipe` veya `Ekran D-Pad`).
  - `SettingsState`: Oyuncunun kontrol şemasını ve ses/titreşim tercihlerini anında değiştirebilmesi.
  - Mobil yaşam döngüsü bağlantıları: `love.focus(false)` olduğunda `PlayState` otomatik olarak `PauseState`'e geçer; `love.quit()` anında kayıt güvenle diske yazılır.

---

## Faz 4 — Bitti Tanımı (Definition of Done)

- [ ] MVP (Adım 1–4) tamamen hatasız ve oynanabilir.
- [ ] En az 4 farklı power-up ve kombo sistemi çalışıyor.
- [ ] Yumuşak enterpolasyon, parçacık efektleri, ses ve titreşim (mobil) entegre edildi.
- [ ] Ayarlar ve yüksek skor oyunu kapatıp açınca korunuyor.
- [ ] Hem klavye hem dokunmatik (Swipe + D-Pad) sorunsuz çalışıyor.

---

**Sonraki Adım:** [Faz 5 — Görsel Varlıklar, Ses ve Mobil UI/UX](./05-gorsel-ses-ve-ui-ux.md)
