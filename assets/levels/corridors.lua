-- Faz 4: Koridorlar Haritası (Corridors)
-- 15 x 21 ızgara: Üst ve alt yarıda yatay geçitli paralel engeller
-- Güvenlik koridoru (6..11, 11) tamamen açık, tüm boş hücreler tek bağlı bileşen.

return {
    id = "corridors",
    name = "CORRIDORS",
    obstacles = {
        -- Üst yatay duvar (ortada 7..9 ve yanlarda 1..2, 14..15 açık)
        { col = 3, row = 6 }, { col = 4, row = 6 }, { col = 5, row = 6 }, { col = 6, row = 6 },
        { col = 10, row = 6 }, { col = 11, row = 6 }, { col = 12, row = 6 }, { col = 13, row = 6 },

        -- Alt yatay duvar (ortada 7..9 ve yanlarda 1..2, 14..15 açık)
        { col = 3, row = 16 }, { col = 4, row = 16 }, { col = 5, row = 16 }, { col = 6, row = 16 },
        { col = 10, row = 16 }, { col = 11, row = 16 }, { col = 12, row = 16 }, { col = 13, row = 16 },
    },
}
