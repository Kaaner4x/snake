-- Faz 3: HUD ve Alt Kontrol Alanı İskeleti

local Config = require("src.config")

local Hud = {}
Hud.__index = Hud

function Hud.new()
    return setmetatable({}, Hud)
end

function Hud:draw(sim, highScore, controlMode)
    local hud = Config.LAYOUT.HUD
    local controls = Config.LAYOUT.CONTROLS

    -- Üst HUD paneli
    love.graphics.setColor(Config.COLORS.BOARD_TILE_A)
    love.graphics.rectangle("fill", hud.x, hud.y, hud.width, hud.height)

    love.graphics.setColor(Config.COLORS.TEXT_PRIMARY)
    love.graphics.print(string.format("SCORE: %d", sim.score), 30, 28)
    love.graphics.print(string.format("BEST: %d", highScore or 0), 30, 54)

    love.graphics.setColor(Config.COLORS.TEXT_MUTED)
    love.graphics.printf(
        string.format("MODE: %s | TICK: %.1f/s", string.upper(sim.mode), sim:getCellsPerSecond()),
        30,
        84,
        hud.width - 60,
        "left"
    )
    love.graphics.printf("[P / ESC] PAUSE", 30, 28, hud.width - 60, "right")

    -- Alt kontrol alanı rehberi
    love.graphics.setColor(Config.COLORS.BOARD_TILE_A)
    love.graphics.rectangle("fill", controls.x, controls.y, controls.width, controls.height)

    love.graphics.setColor(Config.COLORS.TEXT_MUTED)
    local hint = (controlMode == "dpad")
        and "CONTROL: D-PAD (Faz 5 UI) | WASD / ARROWS"
        or "CONTROL: SWIPE AREA | WASD / ARROWS"
    love.graphics.printf(hint, 20, controls.y + controls.height / 2 - 8, controls.width - 40, "center")
end

return Hud
