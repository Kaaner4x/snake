# Faz 6: Test, Hata Ayıklama (Debugging) ve Performans Optimizasyonu

"Benim bilgisayarımda 2 dakika oynadım, çalıştı" demek bir oyunu yayınlamak için yeterli değildir. Özellikle mobil mağazalarda 1 yıldızlı yorumların büyük kısmı **nadir ama can sıkıcı uç durum (edge-case) hatalarından** ve **eski cihazlardaki kasma/çökmelerden** kaynaklanır.

---

## 6.1 Otomatik Birim Testleri (Unit Testing)

Faz 3'te `src/game/` klasörünü LÖVE'den tamamen bağımsız (saf Lua) tutmamızın meyvesini burada topluyoruz.

### Test Koşucusu Seçimi (LuaJIT / Lua 5.1 Uyumuna Dikkat!)
LÖVE 11.5 içinde **LuaJIT (Lua 5.1)** çalışır. Testleri sisteminizdeki ayrı bir Lua 5.4 ile çalıştırırsanız sürüm farkları (`//`, `table.unpack` vb.) sizi yanıltabilir. Bu yüzden şu iki yoldan birini seçin:
- **Seçenek 1 (En Pratik — Ek Kurulum Gerektirmez):** `main.lua` içine `--test` argümanı desteği ekleyin (`lovec . --test` çalıştırıldığında `tests/run_tests.lua` çalışır, sonuçları konsola yazar ve `love.event.quit(exitCode)` ile çıkar). Böylece testler %100 LÖVE'nin kendi LuaJIT motorunda çalışır.
- **Seçenek 2 (Bağımsız CLI):** **LuaJIT** (`luajit tests/run_tests.lua`) veya Lua 5.1 uyumlu **Busted** (`busted tests/`).

### Yılan Oyunu İçin Mutlaka Test Edilmesi Gereken 10 Kritik Uç Durum

| # | Test Senaryosu | Beklenen Doğru Davranış |
| :-: | :--- | :--- |
| 1 | **Hızlı 180° Girdi (Sağ → Yukarı → Sol aynı tick'te)** | Yılan kendi boynuna çarpıp ölmemeli; 1. tick'te Yukarı, 2. tick'te Sola dönmeli. |
| 2 | **Doğrudan Ters Yön (Sağ → Sol)** | Komut tamamen yok sayılmalı, yılan sağa devam etmeli. |
| 3 | **Kuyruk Ucunu Takip Etme** | Yılan büyümüyorsa, başı tam o tick'te boşalan kuyruk ucuna girdiğinde **ölmemeli**. |
| 4 | **Büyürken Kuyruk Ucuna Girme** | Yılan o tick'te büyüyorsa kuyruk ucu boşalmaz; bu durumda çarpışma olmalı. |
| 5 | **Izgara %100 Dolduğunda (Kazanma Durumu)** | Yeni yem ararken sonsuz döngüye girmemeli; `state = "won"` tetiklenmeli. |
| 6 | **Hayalet (Ghost) Modu Süresi Biterken** | Yılan bir duvarın veya kendi gövdesinin üzerindeyken Hayalet modu biterse ne olacağı net tanımlı olmalı (ör. gövde içinden çıkana kadar kısa tolerans veya anında ölüm — belirsiz davranış olmamalı). |
| 7 | **Kısaltma (Shrink) Power-Up'ı Kısa Yılanda** | Yılan 3 birim uzunluğundayken "3 kısalt" alırsa uzunluk `0` veya negatif olmamalı; minimum uzunluk (ör. `2` veya `3`) korunmalı. |
| 8 | **Arka Plana Atma / Dev `dt` Sıçraması** | Oyun 5 saniye donup geri geldiğinde yılan bir anda 40 kare ileri ışınlanıp duvara çarpmamalı (`dt = math.min(dt, 0.25)` + `love.focus(false)` auto-pause). |
| 9 | **Bozuk Kayıt Dosyası** | `save.dat` elle bozulduğunda veya silindiğinde oyun çökmeden varsayılan ayarlarla açılmalı. |
| 10 | **Aynı Anda Birden Fazla Parmak (Multi-Touch)** | Mobilde bir parmak ekrandayken diğer parmak yanlışlıkla dokunursa swipe yönü saçmalamamalı (aktif `touchId` takip edilmeli). |

---

## 6.2 Hata Ayıklama (Debugging) Araçları

Geliştirme sırasında işinizi 10 kat hızlandıracak küçük bir **Debug Modu** (`F3` tuşu veya gizli geliştirici anahtarıyla açılıp kapanan) ekleyin:
- **FPS ve Bellek Göstergesi:**
  - `love.timer.getFPS()`
  - `collectgarbage("count")` (KB cinsinden Lua bellek kullanımı — sürekli artıyorsa bellek sızıntısı var demektir!).
  - `love.graphics.getStats()` (draw call sayısı ve aktif doku belleği).
- **Izgara ve Hitbox Görünümü:** Hücre koordinatlarını ve butonların gerçek dokunma alanlarını ince çizgilerle gösterme.
- **Zaman Kontrolü / Hile Tuşları (yalnızca Debug build'de):**
  - `1–5` tuşlarıyla anında istenen power-up'ı test etme.
  - `G` tuşuyla yılanı 5 birim uzatma (uzun yılan ve kuyruk çarpışmasını hızlı test etmek için).
  - *Kritik Kural:* Yayın (Release) paketinde `DEBUG = false` olmalı!

---

## 6.3 Mobil Performans ve Pil Optimizasyonu

LÖVE, LuaJIT sayesinde çok hızlıdır; ancak mobilde kötü alışkanlıklar takılmalara (micro-stutter) yol açar:

1. **Çöp Toplayıcı (Garbage Collection — GC) Baskısını Önleyin:**
   - `love.update(dt)` ve `love.draw()` saniyede 60–120 kez çalışır. Bu fonksiyonların içinde her karede yeni tablolar (`local pos = {x=1, y=2}`), yeni fontlar veya yeni `Image`/`Source` nesneleri **oluşturmayın**.
   - Parçacıklar ve yüzen metinler için nesneleri yeniden kullanın (Object Pooling) veya sabit boyutlu diziler kullanın.
2. **Draw Call Sayısını Azaltın:**
   - Mümkün olduğunca `SpriteBatch` kullanın.
   - `love.graphics.setFont`, `setShader` gibi durum değişikliklerini her nesne için ayrı ayrı yapmak yerine benzer çizimleri gruplayın.
3. **Görsel Boyutları:**
   - Mobil ekran `1080px` genişliğindeyken `4096x4096` çözünürlüklü gereksiz dev PNG'ler kullanmayın; bu hem APK boyutunu şişirir hem eski cihazlarda `love.lowmemory` (RAM yetersizliği) çökmelerine yol açar.
4. **Dikey Senkronizasyon (`vsync`):**
   - `conf.lua` içinde `t.window.vsync = 1` bırakın; gereksiz yere 500 FPS çizip telefonun pilini tüketmeyin.

---

## Faz 6 — Bitti Tanımı (Definition of Done)

- [ ] `src/game/` için otomatik test betiği yazıldı ve yukarıdaki 10 uç durumun tamamı yeşil geçiyor.
- [ ] Debug overlay ile 10 dakikalık kesintisiz oyunda bellek (`collectgarbage("count")`) sabit kalıyor (sızıntı yok).
- [ ] Gerçek bir fiziksel telefonda (sadece emülatörde değil!) test edildi; FPS 60'ta sabit, dokunmatik tepki gecikmesiz.
- [ ] Release derlemesi öncesi `DEBUG = false` doğrulandı.

---

**Sonraki Adım:** [Faz 7 — Paketleme, Mobil Derleme (Android & iOS) ve Yayınlama](./07-mobil-paketleme-ve-yayinlama.md)
