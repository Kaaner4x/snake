# Faz 2: Oyun Tasarımı (GDD — Game Design Document)

Kod yazmaya başlamadan önce **tam olarak ne inşa ettiğimizi** kağıda dökmeliyiz. Oyun geliştiricilerinin en büyük düşmanı, geliştirme ortasında sürekli "şunu da ekleyeyim" diyerek projenin hiç bitmemesine yol açan **Kapsam Kayması (Scope Creep)** problemidir.

---

## 2.1 Çekirdek Oyun Döngüsü (Core Loop)

Her başarılı oyunun birkaç saniyede tekrar eden güçlü bir çekirdek döngüsü vardır:

```text
  Yılanı Yönlendir ──► Yem / Power-Up Topla ──► Skor & Kombo Kazan + Büyü
         ▲                                                   │
         │                                                   ▼
  Tekrar Oyna ◄── Yüksek Skor & Ödül Aç ◄── Alan Daralır / Risk Artar
```

---

## 2.2 Kritik Tasarım Kararı: Hareket Modeli

"2D Gelişmiş Yılan" denince iki ana yaklaşım vardır. **Bu karar tüm mimariyi belirler** ve en başta verilmelidir:

| Özellik | Seçenek A: Izgara (Grid) + Yumuşak Enterpolasyon (ÖNERİLEN) | Seçenek B: Serbest Analog Hareket (Slither.io tarzı) |
| :--- | :--- | :--- |
| **Oynanış Hissi** | Klasik stratejik Snake hissi + modern akıcı animasyon | Arcade, akıcı ama mobilde hassas kontrol gerektirir |
| **Mobil Kontrol** | Swipe (kaydırma) ve D-Pad ile çok doğal ve hatasız | Sanal joystick zorunlu; küçük ekranda parmak görüşü kapatabilir |
| **Çarpışma Mantığı** | Hücre tabanlı (`O(1)`), kesin ve hatasız | Sürekli geometri (daire-segment çakışması), daha karmaşık |
| **İlk Oyun İçin Risk** | **Düşük** — öğrenmesi, test etmesi ve cilalaması kolay | **Orta-Yüksek** — segment takip fiziği ve kenar durumları zorlayıcı |

> **Önerilen Karar:** **Seçenek A (Grid Mantığı + Yumuşak Görsel Enterpolasyon)**.
> Arka planda oyun net bir ızgarada (ör. `15 x 21` dikey mobil ızgara) çalışır; ekrana çizerken yılanın başı ve kuyruğu iki hücre arasında pürüzsüz kaydırılır (`lerp`). Böylece hem klasik stratejik kesinlik hem de modern, akıcı bir görünüm elde edilir.

---

## 2.3 Ekran Yönelimi (Portrait vs Landscape)

Mobilde yayınlamak istediğimiz için bu kararı da şimdiden vermeliyiz:
- **Dikey (Portrait — 9:16 önerilir):** Tek elle oynanabilir (metroda/otobüste oynanan hiper-gündelik ve arcade mobil oyunların standardı). Örnek sanal yerleşim (`540 x 960` sanal çözünürlük, `32px` hücre boyutu):
  - **Üst HUD (~120px):** Skor, kombo çubuğu, aktif power-up ikonları, Duraklat butonu.
  - **Oyun Alanı (`15 x 21` hücre = `480 x 672px`):** Yatayda `30px` kenar boşluğuyla tam ortalanmış ızgara.
  - **Alt Kontrol Alanı (~168px):** D-Pad veya rahat başparmak swipe bölgesi.
- **Yatay (Landscape — 16:9):** Masaüstüne daha doğal oturur ama mobilde iki el gerektirir.

> **Öneri:** Mobili hedeflediğimiz için **Dikey (Portrait)** ana tasarım olmalı; masaüstünde pencere dikey (ör. `540 x 960`) açılarak aynı deneyim korunmalıdır.

---

## 2.4 "Gelişmiş" Yılan Mekaniği Kataloğu

Oyunu klasik Nokia yılanından ayıracak gelişmiş özellikler:

### 1. Özel Yemler ve Power-Up'lar
| Öğe | Etki | Süre / Kural |
| :--- | :--- | :--- |
| **Standart Yem (Elma)** | +10 puan, +1 segment, kombo sayacını yeniler | Sürekli haritada 1 adet bulunur |
| **Altın Yem (Bonus)** | +50 puan, hızla kaybolur (zaman çubuklu) | Rastgele aralıklarla 6 sn boyunca belirir |
| **Hayalet (Ghost) Modu** | Yılan kendi gövdesinden ve duvarlardan geçebilir | 5 saniye (son 1.5 sn yanıp sönme uyarısı) |
| **Yavaşlatma (Slow-Mo)** | Oyun hızı %40 azalır, dar alanlardan kaçış sağlar | 6 saniye |
| **2x Çarpan (Double Score)** | Kazanılan tüm puanlar ikiye katlanır | 8 saniye |
| **Makas / Kısaltma** | Yılanın kuyruğundan 3 segment keser (alan açar) | Anlık etki (yılan en az 6 birimse doğar) |
| **Zehirli / Çürük Yem** | Puan düşürür veya geçici ters kontrol verir (kaçınılması gereken tehlike) | İleri seviyelerde / Arcade modda |

### 2. Dinamik Harita Elemanları
- **Sabit Engeller / Duvarlar:** Bölüme özel taş/lazer blokları.
- **Duvar Sarmalama (Wrap-Around):** Sol duvardan çıkıp sağdan girme (Klasik modda kapalı, Zen/Arcade modda açık olabilir).
- **Portallar:** Çift renkli (Mavi ↔ Turuncu) giriş-çıkış hücreleri.
- **Hareketli Engeller veya Kapanan Alanlar:** İleri bölümlerde haritayı canlı tutar.

### 3. Kombo ve Risk-Ödül Sistemi
- Bir yemi yedikten sonraki `4 saniye` içinde bir sonraki yemi yerseniz **Kombo Çarpanı** artar (`x1 → x2 → x3 ... x5`).
- Yılan uzadıkça hız kademeli (ama bir üst limite kadar!) artar; oyuncu daha fazla risk alırken daha hızlı puan toplar.

### 4. Oyun Modları
1. **Klasik Mod:** Duvarlara çarpınca oyun biter, power-up yok, saf skor yarışı.
2. **Gelişmiş / Arcade Mod (Ana Mod):** Power-up'lar, kombo sistemi, dinamik engeller ve artan zorluk.
3. **Bölüm (Campaign) Modu:** Belirli hedefe ulaş (ör. "20 yem topla", "1500 puana ulaş") → sonraki harita açılır.

### 5. İlerleme ve Özelleştirme (Meta-Game)
- Oyun içi toplanan puan/elmaslarla yeni **yılan görünümleri (skins)** (Neon, Piksel Retro, Ejderha, Siberpunk) ve **harita temaları** açma.
- Yerel **Başarımlar (Achievements):** "İlk 1000 Puan", "x5 Kombo", "Duvara Çarpmadan 30 Yem", vb.

---

## 2.5 Kapsam Yönetimi: Fazlandırma (MVP → V1.0 → V2.0)

Her şeyi aynı anda yapmaya çalışırsanız proje yarıda kalır. Özellikleri 3 net sürüme bölün:

| Sürüm | Kapsam | Hedef |
| :--- | :--- | :--- |
| **MVP (Sürüm 0.1)** | Izgara hareketi, input buffer, standart yem, büyüme, duvar & kuyruk çarpışması, skor, yüksek skor, Menü / Oyun / Duraklat / Game Over ekranları. | **Tamamen oynanabilir, hatasız çekirdek oyun.** |
| **V1.0 (İlk Yayın)** | Yumuşak hareket enterpolasyonu, 4–5 temel power-up, kombo sistemi, 3–5 harita/engel düzeni, ses & parçacık efektleri, 2 kontrol modu (Swipe + D-Pad), Android APK/AAB yayını. | **Mağazada yayınlanmaya değer "Gelişmiş 2D Yılan".** |
| **V2.0 (Güncellemeler)** | Portallar, Bölüm (Campaign) modu, Skin mağazası, başarımlar, iOS yayını, çoklu dil (TR/EN). | **Oyuncu bağlılığını artıran içerik genişlemesi.** |

---

## Faz 2 — Bitti Tanımı (Definition of Done)

> **Kesinleştirilmiş Çıktılar:** Tüm Faz 2 kararları [`docs/gdd.md`](./gdd.md) dosyasında yazılı olarak kesinleştirildi ve sayısal sabitler [`src/config.lua`](../src/config.lua) modülüne aktarıldı.

- [x] Hareket modeli kesinleşti (**Grid + Yumuşak Enterpolasyon (`lerp`)**, sabit mantık adımı + 2 kapasiteli Input Queue).
- [x] Ekran yönelimi (**Dikey / Portrait 9:16**, `540 x 960` sanal çözünürlük) ve ızgara boyutu (**`15 x 21`**, `32px` hücre, `120 / 672 / 168 px` dikey yerleşim) seçildi.
- [x] MVP ile V1.0 arasındaki sınır net çizildi; V2.0 özellikleri (portallar, zehirli yem, campaign, skin mağazası, başarımlar, iOS, çoklu dil) "sonra" listesine alındı.
- [x] İlk 5 özel yem / power-up'ın (`golden_food`, `ghost`, `slow`, `double_score`, `shrink`) kuralları, süreleri, uyarı pencereleri ve uç durum davranışları yazılı hale getirildi.

---

**Sonraki Adım:** [Faz 3 — Yazılım Mimarisi ve Proje Klasör Yapısı](./03-mimari-ve-kod-yapisi.md)
