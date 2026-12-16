-- Faz 4: Köşe Blokları Haritası (Box)
-- 15 x 21 ızgara: 4 köşede simetrik küçük L-blokları
-- Güvenlik koridoru (6..11, 11) tamamen açık, tüm boş hücreler tek bağlı bileşen.

return {
    id = "box",
    name = "BOX",
    obstacles = {
        -- Sol üst L-blok
        { col = 3, row = 3 }, { col = 4, row = 3 }, { col = 5, row = 3 },
        { col = 3, row = 4 }, { col = 3, row = 5 },

        -- Sağ üst L-blok
        { col = 13, row = 3 }, { col = 12, row = 3 }, { col = 11, row = 3 },
        { col = 13, row = 4 }, { col = 13, row = 5 },

        -- Sol alt L-blok
        { col = 3, row = 19 }, { col = 4, row = 19 }, { col = 5, row = 19 },
        { col = 3, row = 18 }, { col = 3, row = 17 },

        -- Sağ alt L-blok
        { col = 13, row = 19 }, { col = 12, row = 19 }, { col = 11, row = 19 },
        { col = 13, row = 18 }, { col = 13, row = 17 },
    },
}
