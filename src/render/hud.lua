-- Faz 5: Üst HUD (Skor, Kombo Çubuğu, Aktif Power-Up Süreleri, Duraklat Butonu)
-- ve Alt Kontrol Alanı (Etkileşimli D-Pad veya Swipe Rehberi)
-- Tüm butonlar >= 46px (mobil 44-48dp standardı) ve Safe Area içinde konumlanır.

local Config = require("src.config")
local Button = require("src.ui.button")

local Hud = {}
Hud.__index = Hud

local POWERUP_META = {
    ghost = { label = "GHOST", color = Config.COLORS.POWERUP_GHOST },
    slow = { label = "SLOW", color = Config.COLORS.POWERUP_SLOW },
    double_score = { label = "2X", color = Config.COLORS.POWERUP_DOUBLE },
}

local function makeArrowDrawer(dir)
    return function(btn)
        local cx = btn.x + btn.width / 2
        local cy = btn.y + btn.height / 2
        local s = 11
        if dir == "up" then
            love.graphics.polygon("fill", cx, cy - s, cx + s, cy + s * 0.75, cx - s, cy + s * 0.75)
        elseif dir == "down" then
            love.graphics.polygon("fill", cx, cy + s, cx + s, cy - s * 0.75, cx - s, cy - s * 0.75)
        elseif dir == "left" then
            love.graphics.polygon("fill", cx - s, cy, cx + s * 0.75, cy - s, cx + s * 0.75, cy + s)
        elseif dir == "right" then
            love.graphics.polygon("fill", cx + s, cy, cx - s * 0.75, cy - s, cx - s * 0.75, cy + s)
        end
    end
end

function Hud.new(opts)
    opts = opts or {}
    local self = setmetatable({
        onPause = opts.onPause,
        onDirection = opts.onDirection,
        pauseBtn = nil,
        dpadButtons = {},
    }, Hud)

    -- Üst sağ PAUSE butonu (92x46 -> mobil 44-48dp dokunma hedefine uygun, y: 12..58)
    self.pauseBtn = Button.new({
        x = Config.SCREEN.VIRTUAL_WIDTH - 122,
        y = 12,
        width = 92,
        height = 46,
        label = "PAUSE",
        bgColor = Config.COLORS.BOARD_TILE_B,
        onClick = function()
            if self.onPause then
                self.onPause()
            end
        end,
    })

    -- Alt kontrol alanında (y: 792..959) 4 yönlü büyük başparmak dostu D-Pad butonları (92x56)
    local ctrl = Config.LAYOUT.CONTROLS
    local cx = ctrl.x + ctrl.width / 2
    local cy = ctrl.y + ctrl.height / 2
    local btnW = 92
    local btnH = 56
    local gap = 10

    local defs = {
        { dir = "up",    label = "UP",    x = cx - btnW / 2,         y = cy - btnH - gap / 2 },
        { dir = "down",  label = "DOWN",  x = cx - btnW / 2,         y = cy + gap / 2 },
        { dir = "left",  label = "LEFT",  x = cx - btnW * 1.5 - gap, y = cy - btnH / 2 },
        { dir = "right", label = "RIGHT", x = cx + btnW * 0.5 + gap, y = cy - btnH / 2 },
    }

    for _, d in ipairs(defs) do
        local btn = Button.new({
            x = d.x,
            y = d.y,
            width = btnW,
            height = btnH,
            label = d.label,
            drawIcon = makeArrowDrawer(d.dir),
            bgColor = Config.COLORS.BOARD_TILE_B,
            pressedColor = Config.COLORS.SNAKE_BODY,
        })
        btn.direction = d.dir
        self.dpadButtons[#self.dpadButtons + 1] = btn
    end

    return self
end

function Hud:resetInputs()
    self.pauseBtn:reset()
    for _, btn in ipairs(self.dpadButtons) do
        btn:reset()
    end
end

function Hud:pointerMoved(vx, vy, controlMode)
    self.pauseBtn:pointerMoved(vx, vy)
    if controlMode == "dpad" then
        for _, btn in ipairs(self.dpadButtons) do
            btn:pointerMoved(vx, vy)
        end
    end
end

function Hud:pointerPressed(vx, vy, pointerId, controlMode)
    if self.pauseBtn:pointerPressed(vx, vy, pointerId) then
        return true
    end
    if controlMode == "dpad" then
        for _, btn in ipairs(self.dpadButtons) do
            if btn:pointerPressed(vx, vy, pointerId) then
                -- D-Pad yönü basıldığı anda gecikmesiz tetiklenir
                if self.onDirection then
                    self.onDirection(btn.direction)
                end
                return true
            end
        end
    end
    return false
end

function Hud:pointerReleased(vx, vy, pointerId, controlMode)
    if self.pauseBtn:pointerReleased(vx, vy, pointerId) then
        return true
    end
    if controlMode == "dpad" then
        for _, btn in ipairs(self.dpadButtons) do
            if btn:pointerReleased(vx, vy, pointerId) then
                return true
            end
        end
    end
    return false
end

function Hud:draw(sim, highScore, controlMode, fonts)
    if not (love and love.graphics) then
        return
    end

    local hud = Config.LAYOUT.HUD
    local controls = Config.LAYOUT.CONTROLS

    -- Üst HUD paneli
    love.graphics.setColor(Config.COLORS.BOARD_TILE_A)
    love.graphics.rectangle("fill", hud.x, hud.y, hud.width, hud.height)

    -- Üst band (y: 10..62): Skor, En İyi Skor, Mod/Harita/Hız
    if fonts then fonts:set("heading") end
    love.graphics.setColor(Config.COLORS.TEXT_PRIMARY)
    love.graphics.print(string.format("SCORE: %d", sim.score), 30, 10)

    if fonts then fonts:set("small") end
    love.graphics.setColor(Config.COLORS.TEXT_MUTED)
    love.graphics.print(
        string.format("BEST: %d  |  %s  |  %s  |  %.1f/s",
            highScore or 0,
            string.upper(sim.mode),
            string.upper(sim.map or "open"),
            sim:getCellsPerSecond()
        ),
        30,
        40
    )

    -- Alt band (y: 95..112): Kombo çubuğu (Power-Up rozetlerinden tamamen ayrı)
    if sim.comboTimer and sim.comboTimer > 0 then
        local ratio = math.max(0, math.min(1, sim.comboTimer / Config.SCORING.COMBO_WINDOW_SEC))
        local barX = 30
        local barY = 98
        local barW = 190
        local barH = 10
        local comboColor = (sim.comboMultiplier >= 4) and Config.COLORS.FOOD_GOLDEN or Config.COLORS.SNAKE_HEAD

        love.graphics.setColor(Config.COLORS.BOARD_TILE_B)
        love.graphics.rectangle("fill", barX, barY, barW, barH, 4, 4)
        love.graphics.setColor(comboColor)
        love.graphics.rectangle("fill", barX, barY, barW * ratio, barH, 4, 4)

        if fonts then fonts:set("small") end
        love.graphics.setColor(comboColor)
        love.graphics.print(string.format("x%d COMBO", sim.comboMultiplier), barX + barW + 8, barY - 3)
    end

    -- Orta band (y: 64..88): Aktif süreli Power-Up rozetleri (3 rozet aynı anda çakışmasız sığar)
    local activeList = sim.powerups:getActiveList()
    if sim.ghostGraceActive and not sim.powerups:isActive("ghost") then
        activeList[#activeList + 1] = {
            id = "ghost",
            remainingSec = 0,
            isWarning = true,
            isGrace = true,
        }
    end

    if fonts then fonts:set("small") end
    local pillRightX = Config.SCREEN.VIRTUAL_WIDTH - 30
    local pillY = 64
    local pillH = 24
    local pillW = 92
    for i = #activeList, 1, -1 do
        local entry = activeList[i]
        local meta = POWERUP_META[entry.id]
        if meta then
            local px = pillRightX - pillW
            local blink = entry.isWarning and (math.sin((sim.elapsedTime or 0) * 20.0) < 0)
            local alpha = blink and 0.35 or 0.95

            love.graphics.setColor(meta.color[1], meta.color[2], meta.color[3], 0.22 * alpha)
            love.graphics.rectangle("fill", px, pillY, pillW, pillH, 6, 6)
            love.graphics.setColor(meta.color[1], meta.color[2], meta.color[3], alpha)
            love.graphics.setLineWidth(1.5)
            love.graphics.rectangle("line", px, pillY, pillW, pillH, 6, 6)

            local txt = entry.isGrace
                and "GHOST!"
                or string.format("%s %.1fs", meta.label, entry.remainingSec)
            love.graphics.printf(txt, px, pillY + 4, pillW, "center")
            pillRightX = px - 8
        end
    end

    -- PAUSE butonu
    self.pauseBtn:draw(fonts and fonts:get("body") or nil)

    -- Alt kontrol alanı
    love.graphics.setColor(Config.COLORS.BOARD_TILE_A)
    love.graphics.rectangle("fill", controls.x, controls.y, controls.width, controls.height)

    if controlMode == "dpad" then
        for _, btn in ipairs(self.dpadButtons) do
            btn:draw(fonts and fonts:get("body") or nil)
        end
    else
        love.graphics.setColor(Config.COLORS.BOARD_TILE_B)
        love.graphics.rectangle("fill", 30, controls.y + 18, controls.width - 60, controls.height - 36, 12, 12)
        love.graphics.setColor(Config.COLORS.BOARD_BORDER)
        love.graphics.setLineWidth(1.5)
        love.graphics.rectangle("line", 30, controls.y + 18, controls.width - 60, controls.height - 36, 12, 12)
        if fonts then fonts:set("body") end
        love.graphics.setColor(Config.COLORS.TEXT_PRIMARY)
        love.graphics.printf(
            "SWIPE HERE TO STEER",
            30,
            controls.y + controls.height / 2 - 22,
            controls.width - 60,
            "center"
        )
        if fonts then fonts:set("small") end
        love.graphics.setColor(Config.COLORS.TEXT_MUTED)
        love.graphics.printf(
            "WASD / ARROWS  |  P / ESC: PAUSE",
            30,
            controls.y + controls.height / 2 + 6,
            controls.width - 60,
            "center"
        )
    end
end

return Hud
