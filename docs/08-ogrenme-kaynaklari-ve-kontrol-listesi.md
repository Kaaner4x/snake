# Faz 8: Öğrenme Yol Haritası, Riskler ve Uçtan Uca Ana Kontrol Listesi

Bu son doküman, sıfırdan başlayan bir geliştiricinin motivasyonunu kaybetmeden projeyi bitirebilmesi için **haftalık çalışma takvimini**, **en sık yapılan 10 hatayı** ve tüm projenin **tek sayfalık kontrol listesini** içerir.

---

## 8.1 Gerçekçi 10 Haftalık Çalışma Planı (Günde 1–2 Saat)

| Hafta | Odak | Çıktı |
| :---: | :--- | :--- |
| **1** | Lua temelleri + LÖVE kurulumu + ilk pencere | Ekranda klavyeyle hareket eden test karesi |
| **2** | GDD (Oyun Tasarımı) + Proje klasör mimarisi + Viewport | Boş ama sağlam iskelet (`StateManager`, `Viewport`, `Input`) |
| **3** | Izgara, yılan hareketi, Fixed Timestep, Input Queue | Hatasız yön değiştiren yılan |
| **4** | Yem üretimi, büyüme, çarpışma, Menü/Pause/GameOver | **MVP (Sürüm 0.1) TAMAMLANDI!** |
| **5** | Power-up'lar (Ghost, Slow, 2x, Shrink, Altın Yem) + Kombo | Gelişmiş oynanış döngüsü |
| **6** | Harita/engel düzenleri + Yumuşak enterpolasyon + Göz/animasyon | Akıcı ve modern görünüm |
| **7** | Parçacıklar, Screen Shake, ses/müzik, Türkçe font, Ayarlar/Kayıt | Cilalanmış masaüstü sürümü |
| **8** | Mobil UI/UX (Swipe + D-Pad, Safe Area) + Birim & Uç Durum Testleri | Testleri geçen, mobil hazır `game.love` |
| **9** | Android SDK/NDK + `love-android` kurulumu, APK/AAB derleme, gerçek cihaz testi | Telefonda çalışan imzalı Android sürümü |
| **10** | Mağaza görselleri, gizlilik politikası, itch.io + Google Play Kapalı Test yayını | **V1.0 YAYINLANDI!** |

---

## 8.2 Yeni Başlayanların En Sık Yaptığı 10 Hata

1. **Box2D (`love.physics`) ile yılan yapmaya çalışmak:** Gereksiz fizik hatalarına ve zaman kaybına yol açar; ızgara mantığı çok daha temizdir.
2. **Tüm kodu `main.lua` içine yığmak:** 400 satırı geçince hata bulmak imkânsızlaşır; en baştan modüllere bölün.
3. **Input Queue yazmamak:** Oyuncular hızlı dönüşlerde kendi boynuna çarpıp ölünce oyunun "bozuk" olduğunu düşünür.
4. **Önce grafik/skin/mağaza yapıp oynanışı sona bırakmak:** Önce renkli karelerle eğlenceli bir MVP bitirin, sonra süsleyin.
5. **`local` yazmayı unutmak:** Global değişkenler beklenmedik çakışmalara ve performans düşüşüne yol açar.
6. **Windows'ta çalışıyor diye dosya adlarında büyük/küçük harfe dikkat etmemek:** Android/iOS'ta anında `Could not open file` hatasıyla çöker.
7. **Mobil ölçekleme ve Safe Area'yı sonraya bırakmak:** Sonradan eklemek tüm UI koordinatlarını baştan yazdırır.
8. **`love.draw` içinde `newFont` / `newImage` veya her karede tablo üretmek:** Telefonda saniyeler içinde takılmaya ve aşırı ısınmaya yol açar.
9. **Keystore dosyasını Git'e yüklemek veya yedeğini almamak:** Güvenlik açığı oluşturur veya oyunu bir daha güncelleyememenize neden olur.
10. **Sadece emülatörde test edip gerçek telefona bakmamak:** Dokunmatik hissiyat, çentik (notch) ve gerçek performans ancak fiziksel cihazda anlaşılır.

---

## 8.3 Güvenilir Öğrenme Kaynakları

- **LÖVE Resmi Wiki:** [love2d.org/wiki](https://love2d.org/wiki/Main_Page) — Tüm API'ler, `conf.lua` ayarları ve paketleme rehberi.
- **Sheepolution — How to LÖVE:** [sheepolution.com/learn/book/contents](https://sheepolution.com/learn/book/contents) — Sıfırdan başlayanlar için en iyi ücretsiz LÖVE + Lua kitabı.
- **Lua 5.1 Referans Kılavuzu:** [lua.org/manual/5.1](https://www.lua.org/manual/5.1/) — LÖVE (LuaJIT) Lua 5.1 standardını temel alır.
- **love-android Resmi Deposu:** [github.com/love2d/love-android](https://github.com/love2d/love-android) — Güncel Android derleme talimatları.

---

## 8.4 Uçtan Uca Ana Kontrol Listesi (Master Checklist)

### Faz 1 — Kurulum
- [x] LÖVE 11.5 (stable) kuruldu ve `lovec --version` doğrulandı.
- [ ] VS Code + LuaLS + LÖVE eklentileri kuruldu. *(Workspace yapılandırması `.luarc.json` ve `.vscode/` hazır; eklenti kurulumu kullanıcıya bırakıldı.)*
- [x] `.gitignore` Lua/LÖVE ve mobil derleme/keystore dosyalarını dışlayacak şekilde güncellendi.

### Faz 2 — Tasarım (GDD)
- [x] Hareket modeli (Grid + Yumuşak Enterpolasyon) ve ekran yönelimi (Portrait `540 x 960`, `15 x 21` ızgara) kararlaştırıldı. *(Bkz. `docs/gdd.md` ve `src/config.lua`)*
- [x] MVP ve V1.0 kapsamları ile ilk 5 power-up kuralı netleştirildi. *(Bkz. `docs/gdd.md`)*

### Faz 3 — Mimari
- [x] Klasör yapısı (`src/core`, `src/game`, `src/states`, `src/render`, `src/ui`, `assets`, `tests`) oluşturuldu.
- [x] `src/game/` saf Lua (LÖVE bağımsız) tutuldu.
- [x] `StateManager`, `Viewport` (Safe Area destekli), `Input`, `SaveManager` kuruldu.

### Faz 4 — Çekirdek ve Gelişmiş Mekanikler
- [x] Sabit timestep + Input Queue (180° dönüş korumalı) çalışıyor.
- [x] Yem üretimi (boş hücre havuzu + kazanma durumu) ve çarpışma (kuyruk ucu kuralı dahil) çalışıyor.
- [x] Menü, Oyun, Duraklat, Game Over ve Ayarlar ekranları tamamlandı.
- [x] Power-up'lar, kombo sistemi ve engel haritaları eklendi.
- [x] Yumuşak enterpolasyon, parçacıklar, ekran sarsıntısı, ses/müzik ve titreşim eklendi.

### Faz 5 — Görsel, Ses ve Mobil UX
- [x] Türkçe karakter destekli `.ttf` font yüklendi. *(`assets/fonts/cascadia_mono.ttf`, `src/core/font_manager.lua`)*
- [x] Sesler `static` (SFX) / `stream` (müzik `.ogg`) olarak ayrıldı. *(`assets/audio/sfx/*.wav` + `assets/audio/music/bgm.ogg`, 6 seslik havuz)*
- [x] Swipe ve D-Pad kontrol seçenekleri çalışıyor; butonlar Safe Area içinde. *(Tüm butonlar >= 46px)*
- [x] Kullanılan tüm harici varlıkların lisans uyumu kontrol edildi. *(Bkz. `assets/LICENSES.md`)*

### Faz 6 — Test ve Optimizasyon
- [ ] 10 kritik uç durum otomatik birim testleriyle doğrulandı.
- [ ] 10 dakikalık oyunda bellek sızıntısı olmadığı doğrulandı.
- [ ] Release öncesi `DEBUG = false` yapıldı.

### Faz 7 — Paketleme ve Yayınlama
- [ ] Tüm dosya adları küçük harf (`snake_case`) doğrulandı.
- [ ] `game.love` paketi bağımsız test edildi.
- [ ] Mobil yaşam döngüsü (`love.focus`, `love.lowmemory`, Android geri tuşu) test edildi.
- [ ] Android `NoRecord` imzalı `.aab` üretildi ve fiziksel cihazda test edildi.
- [ ] Keystore Git dışında güvenle yedeklendi.
- [ ] Gizlilik politikası, mağaza görselleri ve Google Play kapalı test / itch.io yayını tamamlandı.
