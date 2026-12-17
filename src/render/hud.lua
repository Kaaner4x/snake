-- Modern Üst HUD (Skor, Süre/Bölüm Hedefi, Kombo Çubuğu, Aktif Power-Up Rozetleri, Duraklat)
-- ve Alt Kontrol Alanı (Etkileşimli D-Pad veya Swipe Rehberi)
-- Tüm butonlar >= 46px (mobil 44-48dp standardı) ve Safe Area içinde konumlanır.

local Config = require("src.config")
local Button = require("src.ui.button")
local Levels = require("src.game.levels")

local Hud = {}
Hud.__index = Hud

local POWERUP_META = {
    ghost = { label = "GHOST", color = Config.COLORS.POWERUP_GHOST },
    slow = { label = "SLOW", color = Config.COLORS.POWERUP_SLOW },
    magnet = { label = "MAGNET", color = Config.COLORS.POWERUP_MAGNET },
    double_score = { label = "2X", color = Config.COLORS.POWERUP_DOUBLE },
    shield = { label = "SHIELD", color = Config.COLORS.POWERUP_SHIELD },
    poison_fruit = { label = "INVERT", color = Config.COLORS.FRUIT_POISON },
}

local function makeArrowDrawer(dir)
    return function(btn)
        local cx = btn.x + btn.width / 2
        local cy = btn.y + btn.height / 2 + (btn.pressed and 2 or 0)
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
        onDash = opts.onDash,
        onShockwave = opts.onShockwave,
        pauseBtn = nil,
        dashBtn = nil,
        blastBtn = nil,
        dpadButtons = {},
        displayedScore = 0,
    }, Hud)

    -- Üst sağ PAUSE butonu (92x46 -> y: 12..58, power-up bandı y=64 üstünde)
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

    -- Mobil Aktif Yetenek Butonları (DASH & BLAST — D-Pad ve Swipe ile sıfır çakışma, 96x56 >= 44px)
    self.dashBtn = Button.new({
        x = 12,
        y = cy - btnH / 2,
        width = 96,
        height = 56,
        label = "DASH",
        bgColor = { 0.14, 0.13, 0.08, 0.96 },
        accentColor = Config.COLORS.ABILITY_DASH,
        onClick = function()
            if self.onDash then
                self.onDash()
            end
        end,
    })

    self.blastBtn = Button.new({
        x = Config.SCREEN.VIRTUAL_WIDTH - 108,
        y = cy - btnH / 2,
        width = 96,
        height = 56,
        label = "BLAST",
        bgColor = { 0.08, 0.14, 0.20, 0.96 },
        accentColor = Config.COLORS.ABILITY_BLAST,
        onClick = function()
            if self.onShockwave then
                self.onShockwave()
            end
        end,
    })

    return self
end

function Hud:resetInputs()
    self.pauseBtn:reset()
    self.dashBtn:reset()
    self.blastBtn:reset()
    for _, btn in ipairs(self.dpadButtons) do
        btn:reset()
    end
end

function Hud:resetDisplay()
    self.displayedScore = 0
end

function Hud:update(dt, sim)
    if not sim or type(dt) ~= "number" or dt <= 0 then
        return
    end
    local target = sim.score or 0
    if self.displayedScore < target then
        local diff = target - self.displayedScore
        local step = math.max(1, diff * math.min(1, dt * 14))
        self.displayedScore = math.min(target, self.displayedScore + step)
    elseif self.displayedScore > target then
        self.displayedScore = target
    end
end

function Hud:pointerMoved(vx, vy, controlMode)
    self.pauseBtn:pointerMoved(vx, vy)
    self.dashBtn:pointerMoved(vx, vy)
    self.blastBtn:pointerMoved(vx, vy)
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
    if self.dashBtn:pointerPressed(vx, vy, pointerId) then
        return true
    end
    if self.blastBtn:pointerPressed(vx, vy, pointerId) then
        return true
    end
    if controlMode == "dpad" then
        for _, btn in ipairs(self.dpadButtons) do
            if btn:pointerPressed(vx, vy, pointerId) then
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
    if self.dashBtn:pointerReleased(vx, vy, pointerId) then
        return true
    end
    if self.blastBtn:pointerReleased(vx, vy, pointerId) then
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
    local shownScore = math.floor(self.displayedScore + 0.5)

    -- Modern koyu HUD paneli + alt neon çizgi
    love.graphics.setColor(0.068, 0.088, 0.138, 0.98)
    love.graphics.rectangle("fill", hud.x, hud.y, hud.width, hud.height)
    love.graphics.setColor(Config.COLORS.BOARD_BORDER[1], Config.COLORS.BOARD_BORDER[2], Config.COLORS.BOARD_BORDER[3], 0.45)
    love.graphics.rectangle("fill", 0, hud.height - 2, hud.width, 2)

    -- Üst band: Skor + Mod-özel bilgi
    if fonts then fonts:set("heading") end
    love.graphics.setColor(Config.COLORS.TEXT_PRIMARY)
    love.graphics.print(string.format("SCORE: %d", shownScore), 30, 10)

    -- Zamana Karşı geri sayım rozeti
    if sim:isTimedMode() and sim.timeRemaining ~= nil then
        local tr = sim.timeRemaining
        local urgent = tr <= 10.0
        local blink = urgent and (math.sin((sim.elapsedTime or 0) * 14.0) < 0)
        local tCol = urgent and Config.COLORS.FOOD_STANDARD or Config.COLORS.ACCENT_TIME
        love.graphics.setColor(tCol[1], tCol[2], tCol[3], blink and 0.45 or 1.0)
        love.graphics.print(string.format("%.1fs", tr), 240, 10)
    elseif sim:isCampaignMode() and sim.campaignTargetFood then
        love.graphics.setColor(Config.COLORS.ACCENT_CAMP)
        love.graphics.print(
            string.format("LVL %d/%d", sim.campaignLevel, Levels.getCampaignCount()),
            235,
            10
        )
    elseif sim:isZenMode() then
        love.graphics.setColor(Config.COLORS.ACCENT_ZEN)
        love.graphics.print("ZEN", 250, 10)
    end

    if fonts then fonts:set("small") end
    love.graphics.setColor(Config.COLORS.TEXT_MUTED)
    local modeLabel = (Config.MODES[sim.mode] and Config.MODES[sim.mode].label) or string.upper(sim.mode)
    love.graphics.print(
        string.format("BEST: %d  |  %s  |  %s  |  %.1f/s",
            highScore or 0,
            modeLabel,
            string.upper(sim.map or "open"),
            sim:getCellsPerSecond()
        ),
        30,
        40
    )

    -- Bölüm Modu hedef yem çubuğu (sol orta band)
    if sim:isCampaignMode() and sim.campaignTargetFood then
        local ratio = math.max(0, math.min(1, sim.standardFoodEaten / sim.campaignTargetFood))
        local bx, by, bw, bh = 30, 68, 165, 14
        love.graphics.setColor(Config.COLORS.BOARD_TILE_B)
        love.graphics.rectangle("fill", bx, by, bw, bh, 5, 5)
        love.graphics.setColor(Config.COLORS.ACCENT_CAMP)
        love.graphics.rectangle("fill", bx, by, bw * ratio, bh, 5, 5)
        love.graphics.setColor(Config.COLORS.TEXT_PRIMARY)
        love.graphics.printf(
            string.format("%d / %d", sim.standardFoodEaten, sim.campaignTargetFood),
            bx,
            by - 1,
            bw,
            "center"
        )
    end

    -- Alt band (y: 95..112): Kombo çubuğu
    if sim.comboTimer and sim.comboTimer > 0 then
        local ratio = math.max(0, math.min(1, sim.comboTimer / Config.SCORING.COMBO_WINDOW_SEC))
        local barX = 30
        local barY = 98
        local barW = 190
        local barH = 10
        local comboColor = (sim.comboMultiplier >= 4) and Config.COLORS.FOOD_GOLDEN or Config.COLORS.SNAKE_HEAD

        love.graphics.setColor(Config.COLORS.BOARD_TILE_B)
        love.graphics.rectangle("fill", barX, barY, barW, barH, 4, 4)
        love.graphics.setColor(comboColor[1], comboColor[2], comboColor[3], 0.30)
        love.graphics.rectangle("fill", barX - 2, barY - 2, barW * ratio + 4, barH + 4, 6, 6)
        love.graphics.setColor(comboColor)
        love.graphics.rectangle("fill", barX, barY, barW * ratio, barH, 4, 4)

        if fonts then fonts:set("small") end
        love.graphics.setColor(comboColor)
        love.graphics.print(string.format("x%d COMBO", sim.comboMultiplier), barX + barW + 8, barY - 3)
    end

    -- Orta band (y: 64..88): Aktif Power-Up rozetleri
    local activeList = sim.powerups:getActiveList()
    if sim.shieldActive then
        activeList[#activeList + 1] = {
            id = "shield",
            remainingSec = 0,
            isWarning = false,
            isCharge = true,
        }
    end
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
    local pillW = 90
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

            local txt
            if entry.isGrace then
                txt = "GHOST!"
            elseif entry.isCharge then
                txt = "SHIELD"
            else
                txt = string.format("%s %.1f", meta.label, entry.remainingSec)
            end
            love.graphics.printf(txt, px, pillY + 4, pillW, "center")
            pillRightX = px - 6
        end
    end

    -- PAUSE butonu
    self.pauseBtn:draw(fonts and fonts:get("body") or nil)

    -- Alt kontrol alanı
    love.graphics.setColor(0.068, 0.088, 0.138, 0.98)
    love.graphics.rectangle("fill", controls.x, controls.y, controls.width, controls.height)
    love.graphics.setColor(Config.COLORS.BOARD_BORDER[1], Config.COLORS.BOARD_BORDER[2], Config.COLORS.BOARD_BORDER[3], 0.45)
    love.graphics.rectangle("fill", 0, controls.y, controls.width, 2)

    -- Enerji Barı + Mobil DASH / BLAST Butonları (Classic mod hariç)
    if sim.mode ~= "classic" then
        local energy = sim.abilityEnergy or 0
        local maxEnergy = Config.ABILITIES.MAX_ENERGY or 100
        local eRatio = math.max(0, math.min(1, energy / maxEnergy))
        local ex, ey, ew, eh = 30, controls.y + 8, Config.SCREEN.VIRTUAL_WIDTH - 60, 8
        love.graphics.setColor(Config.COLORS.BOARD_TILE_B)
        love.graphics.rectangle("fill", ex, ey, ew, eh, 4, 4)
        local eCol = (energy >= sim:getShockwaveCost()) and Config.COLORS.ABILITY_BLAST
            or ((energy >= sim:getDashCost()) and Config.COLORS.ABILITY_DASH or Config.COLORS.TEXT_MUTED)
        love.graphics.setColor(eCol[1], eCol[2], eCol[3], 0.92)
        love.graphics.rectangle("fill", ex, ey, ew * eRatio, eh, 4, 4)

        local dashReady = energy >= sim:getDashCost()
        local blastReady = energy >= sim:getShockwaveCost()
        self.dashBtn.label = dashReady and "DASH!" or string.format("DASH %d", sim:getDashCost())
        self.blastBtn.label = blastReady and "BLAST!" or string.format("BLAST %d", sim:getShockwaveCost())
        self.dashBtn.accentColor = dashReady and Config.COLORS.ABILITY_DASH or Config.COLORS.TEXT_MUTED
        self.blastBtn.accentColor = blastReady and Config.COLORS.ABILITY_BLAST or Config.COLORS.TEXT_MUTED
        self.dashBtn:draw(fonts and fonts:get("small") or nil)
        self.blastBtn:draw(fonts and fonts:get("small") or nil)
    end

    if controlMode == "dpad" then
        for _, btn in ipairs(self.dpadButtons) do
            btn:draw(fonts and fonts:get("body") or nil)
        end
    else
        love.graphics.setColor(Config.COLORS.BOARD_TILE_B)
        love.graphics.rectangle("fill", 30, controls.y + 18, controls.width - 60, controls.height - 36, 14, 14)
        love.graphics.setColor(Config.COLORS.BOARD_BORDER[1], Config.COLORS.BOARD_BORDER[2], Config.COLORS.BOARD_BORDER[3], 0.7)
        love.graphics.setLineWidth(1.5)
        love.graphics.rectangle("line", 30, controls.y + 18, controls.width - 60, controls.height - 36, 14, 14)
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
