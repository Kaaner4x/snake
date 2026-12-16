-- Faz 4: Aralıklı Haç Haritası (Cross)
-- 15 x 21 ızgara: Merkez güvenlik koridoru (6..11, 11) açık bırakılmış 4 kollu düzen
-- Tüm boş hücreler tek bağlı bileşen.

return {
    id = "cross",
    name = "CROSS",
    obstacles = {
        -- Üst dikey kol
        { col = 8, row = 4 }, { col = 8, row = 5 }, { col = 8, row = 6 }, { col = 8, row = 7 },

        -- Alt dikey kol
        { col = 8, row = 15 }, { col = 8, row = 16 }, { col = 8, row = 17 }, { col = 8, row = 18 },

        -- Sol yatay kol (kenar col=1 ve merkez col=4..12 açık)
        { col = 2, row = 11 }, { col = 3, row = 11 },

        -- Sağ yatay kol (kenar col=15 ve merkez col=4..12 açık)
        { col = 13, row = 11 }, { col = 14, row = 11 },
    },
}
