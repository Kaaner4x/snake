-- LÖVE 11.5 Yapılandırma Dosyası
local Config = require("src.config")

function love.conf(t)
    t.identity = Config.IDENTITY
    t.version = "11.5"

    t.window.title = "Gelişmiş Yılan"
    t.window.width = Config.SCREEN.VIRTUAL_WIDTH
    t.window.height = Config.SCREEN.VIRTUAL_HEIGHT
    t.window.minwidth = 270
    t.window.minheight = 480
    t.window.resizable = true
    t.window.highdpi = true
    t.window.vsync = 1

    -- Izgara tabanlı yılan oyununda Box2D fizik motoru kullanılmıyor (bkz. docs/gdd.md)
    t.modules.physics = false
end
