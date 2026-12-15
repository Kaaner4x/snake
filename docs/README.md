# 2D Gelişmiş Yılan Oyunu (Lua + LÖVE) — Baştan Sona Geliştirme Rehberi

Bu dokümantasyon seti, daha önce hiç oyun geliştirmemiş bir geliştiricinin **Lua** ve **LÖVE (Love2D)** kullanarak sıfırdan **gelişmiş bir 2D Yılan (Snake) oyunu** tasarlaması, kodlaması, test etmesi ve **masaüstü + mobil (Android / iOS)** platformlarda yayınlaması için gereken **tüm süreçleri** adım adım raporlar.

---

## Büyük Resim: Yol Haritası

Bir oyunu sıfırdan yayınlanabilir hale getirmek yalnızca "kod yazmak" değildir; tasarım, mimari, kullanıcı deneyimi, test ve dağıtım bir bütündür. Süreç 8 ana faza ayrılmıştır:

| Faz | Doküman | Odak Noktası | Tahmini Süre (Başlangıç Seviyesi) |
| :-: | :--- | :--- | :--- |
| **1** | [01 — Ön Hazırlık ve Kurulum](./01-on-hazirlik-ve-kurulum.md) | Oyun döngüsü, fizik motoru kararı, Lua temelleri, LÖVE + VS Code + Git kurulumu | 1 hafta |
| **2** | [02 — Oyun Tasarımı (GDD)](./02-oyun-tasarimi-ve-gdd.md) · [Kesinleştirilmiş GDD](./gdd.md) | Hareket modeli, gelişmiş mekanikler, MVP sınırları, kapsam yönetimi | 3–5 gün |
| **3** | [03 — Mimari ve Kod Yapısı](./03-mimari-ve-kod-yapisi.md) | Klasör yapısı, State Machine, Fixed Timestep, Input Buffering, çözünürlük & kayıt sistemi | 1 hafta |
| **4** | [04 — Çekirdek Mekanikler ve Geliştirme Adımları](./04-cekirdek-mekanikler-ve-gelistirme-adimlari.md) | Sprint bazlı kodlama sırası: temel yılan → power-up'lar → efektler ("juice") → ayarlar | 3–4 hafta |
| **5** | [05 — Görsel, Ses ve Mobil UI/UX](./05-gorsel-ses-ve-ui-ux.md) | Asset üretimi/lisanslama, SpriteBatch, ses formatları, dokunmatik kontroller, Safe Area | 1–2 hafta |
| **6** | [06 — Test, Hata Ayıklama ve Optimizasyon](./06-test-hata-ayiklama-ve-optimizasyon.md) | Birim testleri, yılan oyununa özel uç durumlar, debug araçları, mobil performans/GC | 1 hafta |
| **7** | [07 — Mobil Paketleme ve Yayınlama](./07-mobil-paketleme-ve-yayinlama.md) | `.love` paketleme, Android (`love-android` / AAB / Play Store), iOS (`love-ios` / App Store) | 1–2 hafta |
| **8** | [08 — Öğrenme Yol Haritası ve Kontrol Listesi](./08-ogrenme-kaynaklari-ve-kontrol-listesi.md) | Haftalık çalışma planı, en sık yapılan 10 hata ve uçtan uca Master Checklist | Süreç boyu |

---

## Süreç Akış Diyagramı

```text
[Faz 1: Kurulum & Lua/LÖVE Temelleri]
                 │
                 ▼
[Faz 2: Oyun Tasarımı (GDD) & MVP Sınırları]
                 │
                 ▼
[Faz 3: Mimari, Klasör Yapısı, Input Buffer, Ölçekleme]
                 │
                 ▼
[Faz 4: Çekirdek Mekanikler (MVP) ──► Gelişmiş Mekanikler ──► Game Feel]
                 │                                              ▲
                 ▼                                              │
[Faz 5: Görsel Varlıklar, Ses & Mobil UI/UX] ───────────────────┘
                 │
                 ▼
[Faz 6: Birim Testleri, Uç Durum Testleri & Mobil Performans]
                 │
                 ▼
[Faz 7: Masaüstü Paketleme ──► Android (AAB) ──► iOS (IPA) ──► Mağaza Yayını]
                 │
                 ▼
[Yayın Sonrası: Hata Takibi, Geri Bildirim, Güncellemeler]
```

---

## Bu Rehber Nasıl Kullanılmalı?

1. **Sırayla ilerleyin:** Faz 2'yi (GDD) atlayıp doğrudan kod yazmaya başlamak, proje ortasında mimariyi baştan kurma zorunluluğu doğurur.
2. **Önce MVP (Minimum Viable Product):** "Gelişmiş yılan oyunu" fikri heyecan vericidir; ancak önce **oynanabilir, hatasız temel yılan** (Faz 4 — Adım 1..4) bitirilmeli, ardından power-up'lar, efektler ve mobil paketleme eklenmelidir.
3. **Mobili en baştan düşünün:** Dokunmatik kontrol soyutlaması, sanal çözünürlük (virtual resolution) ve güvenli alan (safe area / çentik) desteğini sonradan eklemek zordur. Faz 3 ve Faz 5'teki kuralları ilk günden uygulayın.
4. **Kontrol listelerini işaretleyin:** Her fazın sonunda "Bitti Tanımı" (Definition of Done) bulunur. Tüm süreci tek yerden izlemek için [08 — Ana Kontrol Listesi](./08-ogrenme-kaynaklari-ve-kontrol-listesi.md) dokümanını kullanın.
