# Asset Lisansları ve Görsel Stil Kaydı

Bu dosya, **Advanced Snake** projesinde kullanılan tüm görsel, yazı tipi ve ses varlıklarının kaynağını ve lisans koşullarını belgeler.

---

## 1. Görsel Stil ve Renk Paleti
- **Stil:** Minimalist / Neon Geometrik (`love.graphics` + `SpriteBatch` zemin katmanı).
- **Harici Görsel/Sprite:** Yok (tüm şekiller, ikonlar ve parçacıklar prosedürel olarak üretilir; sıfır dış lisans riski).
- **Renk Paleti Tek Kaynağı:** `src/config.lua` (`Config.COLORS`).
- **Erişilebilirlik:** Her özel yem ve power-up yalnızca renkle değil, ayırt edici geometrik simgeyle (elmas, hayalet silüeti, kum saati, 2X rozeti, makas/daraltma okları) çizilir.

---

## 2. Ses Varlıkları (`assets/audio/`)

| Dosya | Tür | LÖVE Yükleme Modu | Kaynak / Lisans |
| :--- | :--- | :--- | :--- |
| `assets/audio/sfx/eat.wav` | SFX (16-bit PCM, 22050 Hz) | `static` (havuzlu) | Proje içi prosedürel sentez — **CC0 1.0 (Kamu Malı)** |
| `assets/audio/sfx/golden.wav` | SFX (16-bit PCM, 22050 Hz) | `static` (havuzlu) | Proje içi prosedürel sentez — **CC0 1.0 (Kamu Malı)** |
| `assets/audio/sfx/powerup.wav` | SFX (16-bit PCM, 22050 Hz) | `static` (havuzlu) | Proje içi prosedürel sentez — **CC0 1.0 (Kamu Malı)** |
| `assets/audio/sfx/shrink.wav` | SFX (16-bit PCM, 22050 Hz) | `static` (havuzlu) | Proje içi prosedürel sentez — **CC0 1.0 (Kamu Malı)** |
| `assets/audio/sfx/click.wav` | SFX (16-bit PCM, 22050 Hz) | `static` (havuzlu) | Proje içi prosedürel sentez — **CC0 1.0 (Kamu Malı)** |
| `assets/audio/sfx/gameover.wav` | SFX (16-bit PCM, 22050 Hz) | `static` (havuzlu) | Proje içi prosedürel sentez — **CC0 1.0 (Kamu Malı)** |
| `assets/audio/sfx/win.wav` | SFX (16-bit PCM, 22050 Hz) | `static` (havuzlu) | Proje içi prosedürel sentez — **CC0 1.0 (Kamu Malı)** |
| `assets/audio/music/bgm.ogg` | Müzik (Ogg Vorbis, 44100 Hz) | `stream` (döngüsel) | Proje içi prosedürel sentez — **CC0 1.0 (Kamu Malı)** |

---

## 3. Yazı Tipleri (`assets/fonts/`)

| Dosya | Aile | Türkçe Karakter Desteği | Lisans |
| :--- | :--- | :--- | :--- |
| `assets/fonts/cascadia_mono.ttf` | Cascadia Mono | Tam (`çÇğĞıİöÖşŞüÜ`) | **SIL Open Font License 1.1 (OFL-1.1)** |

### Cascadia Mono Telif ve Lisans Bildirimi

```text
Copyright © 2020 Microsoft Corporation. All Rights Reserved.
Repository: https://github.com/microsoft/cascadia-code

This Font Software is licensed under the SIL Open Font License, Version 1.1.
https://scripts.sil.org/OFL

Permission is hereby granted, free of charge, to any person obtaining a copy
of the Font Software, to use, study, copy, merge, embed, modify, redistribute,
and sell modified and unmodified copies of the Font Software, subject to the
following conditions:

1) Neither the Font Software nor any of its individual components, in Original
or Modified Versions, may be sold by itself.

2) Original or Modified Versions of the Font Software may be bundled,
redistributed and/or sold with any software, provided that each copy contains
the above copyright notice and this license. These can be included either as
stand-alone text files, human-readable headers or in the appropriate
machine-readable metadata fields within text or binary files as long as those
fields can be easily viewed by the user.

3) No Modified Version of the Font Software may use the Reserved Font Name(s)
unless explicit written permission is granted by the corresponding Copyright
Holder. This restriction only applies to the primary font name as presented to
the users.

4) The name(s) of the Copyright Holder(s) or the Author(s) of the Font
Software shall not be used to promote, endorse or advertise any Modified
Version, except to acknowledge the contribution(s) of the Copyright Holder(s)
and the Author(s) or with their explicit written permission.

5) The Font Software, modified or unmodified, in part or in whole, must be
distributed entirely under this license, and must not be distributed under any
other license. The requirement for fonts to remain under this license does not
apply to any document created using the Font Software.

THE FONT SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS
OR IMPLIED, INCLUDING BUT NOT LIMITED TO ANY WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT OF COPYRIGHT, PATENT,
TRADEMARK, OR OTHER RIGHT. IN NO EVENT SHALL THE COPYRIGHT HOLDER BE LIABLE
FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, INCLUDING BUT NOT LIMITED TO ANY
GENERAL, SPECIAL, INDIRECT, INCIDENTAL, OR CONSEQUENTIAL DAMAGES, WHETHER IN
AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF THE USE OR
INABILITY TO USE THE FONT SOFTWARE OR FROM OTHER DEALINGS IN THE FONT SOFTWARE.
```
