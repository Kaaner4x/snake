-- Oyun Ekranı (PlayState)
-- Simülasyon olaylarını parçacık, neon iz, mıknatıs ışını, portal efekti, ekran sarsıntısı,
-- 0.35s Hit-Stop ölüm animasyonu, 3-2-1 başlangıç/devam geri sayımı, ses ve titreşime bağlar.

local Config = require("src.config")
local Simulation = require("src.game.simulation")
local Progression = require("src.game.progression")
local BoardRenderer = require("src.render.board_renderer")
local SnakeRenderer = require("src.render.snake_renderer")
local Effects = require("src.render.effects")
local Hud = require("src.render.hud")

local PlayState = {}
PlayState.__index = PlayState

local POWERUP_VISUALS = {
    ghost = { label = "GHOST!", color = Config.COLORS.POWERUP_GHOST },
    slow = { label = "SLOW-MO!", color = Config.COLORS.POWERUP_SLOW },
    magnet = { label = "MAGNET!", color = Config.COLORS.POWERUP_MAGNET },
    shield = { label = "SHIELD!", color = Config.COLORS.POWERUP_SHIELD },
    double_score = { label = "2X SCORE!", color = Config.COLORS.POWERUP_DOUBLE },
    shrink = { label = "SHRINK!", color = Config.COLORS.POWERUP_SHRINK },
}

local function hasGraphics()
    return (love and love.graphics) ~= nil
end

function PlayState.new(app, opts)
    opts = opts or {}
    local defaultHitStop = hasGraphics() and Config.TIMING.HIT_STOP_SEC or 0
    local defaultCountdownStep = hasGraphics() and Config.TIMING.COUNTDOWN_STEP_SEC or 0

    local self = setmetatable({
        app = app,
        isOpaque = true,
        sim = nil,
        boardRenderer = BoardRenderer.new(),
        snakeRenderer = SnakeRenderer.new(),
        effects = Effects.new(),
        hud = nil,
        hitStopDuration = (opts.hitStopDuration ~= nil) and opts.hitStopDuration or defaultHitStop,
        countdownStepSec = (opts.countdownStepSec ~= nil) and opts.countdownStepSec or defaultCountdownStep,
        hitStopTimer = 0,
        pendingGameOver = false,
        countdownTimer = 0,
        lastCountdownDigit = 0,
        goFlashTimer = 0,
        trailAccumulator = 0,
        visualTime = 0,
    }, PlayState)

    self.hud = Hud.new({
        onPause = function()
            if self.sim and not self.sim.isGameOver and not self.pendingGameOver then
                if self.app.audioManager then
                    self.app.audioManager:playSfx("click")
                end
                self.app.stateManager:push(self.app.states.pause)
            end
        end,
        onDirection = function(dir)
            if self.app.input then
                self.app.input:triggerDirection(dir)
            elseif self.sim then
                self.sim:enqueueDirection(dir)
            end
        end,
    })

    return self
end

function PlayState:startCountdown()
    if self.countdownStepSec and self.countdownStepSec > 0 then
        self.countdownTimer = self.countdownStepSec * 3
        self.lastCountdownDigit = 3
        self.goFlashTimer = 0
    else
        self.countdownTimer = 0
        self.lastCountdownDigit = 0
        self.goFlashTimer = 0
    end
end

function PlayState:bindInput()
    local settings = self.app.saveManager:getSettings()
    self.app.input:setControlMode(settings.controlMode)
    self.app.input:resetTouch()
    self.hud:resetInputs()
    self.app.input:setCallbacks(
        function(dir)
            if self.sim and not self.pendingGameOver then
                self.sim:enqueueDirection(dir)
            end
        end,
        function(action)
            if (action == "pause" or action == "back") and not self.pendingGameOver then
                self.app.stateManager:push(self.app.states.pause)
            end
        end
    )
end

function PlayState:enter(params)
    local settings = self.app.saveManager:getSettings()
    local mode = (params and params.mode) or settings.selectedMode or Config.DEFAULT_MODE
    local map = (params and params.map) or settings.selectedMap or "open"
    local campaignLevel = (params and params.campaignLevel)
        or (self.app.saveManager.getCampaignUnlockedLevel and self.app.saveManager:getCampaignUnlockedLevel())
        or 1
    local rng = (love and love.math and love.math.random) or math.random

    self.sim = Simulation.new({
        mode = mode,
        map = map,
        campaignLevel = campaignLevel,
        rng = rng,
    })
    self.effects:clear()
    self.hud:resetDisplay()
    self.hitStopTimer = 0
    self.pendingGameOver = false
    self.trailAccumulator = 0
    self.visualTime = 0
    self:startCountdown()
    self:bindInput()
end

function PlayState:resume()
    self:bindInput()
    if self.sim and not self.sim.isGameOver and not self.pendingGameOver then
        self:startCountdown()
    end
end

function PlayState:exit()
    self.app.input:resetTouch()
    self.app.input:setCallbacks(nil, nil)
    self.hud:resetInputs()
end

function PlayState:_getActiveTrailColor(skin)
    if self.sim.powerups:isActive("ghost") then
        return Config.COLORS.POWERUP_GHOST
    elseif self.sim.powerups:isActive("magnet") then
        return Config.COLORS.POWERUP_MAGNET
    elseif self.sim.powerups:isActive("double_score") then
        return Config.COLORS.POWERUP_DOUBLE
    elseif self.sim.powerups:isActive("slow") then
        return Config.COLORS.POWERUP_SLOW
    elseif self.sim.shieldActive or self.sim:isShieldInvulnerable() then
        return Config.COLORS.POWERUP_SHIELD
    elseif skin.style == "rainbow" then
        local r, g, b = SnakeRenderer.hsvToRgb((self.visualTime * 0.45) % 1.0, 0.85, 1.0)
        return { r, g, b, 1.0 }
    elseif skin.style == "neon" or skin.style == "fire" then
        return skin.accent or skin.head
    end
    return nil
end

function PlayState:_updateTrail(dt)
    if not self.sim or self.sim.isGameOver then
        return
    end
    local settings = self.app.saveManager:getSettings()
    local skin = Progression.getSkin(settings.selectedSkin)
    local trailColor = self:_getActiveTrailColor(skin)
    if not trailColor then
        return
    end

    self.trailAccumulator = self.trailAccumulator + dt
    if self.trailAccumulator >= 0.045 then
        self.trailAccumulator = 0
        local tail = self.sim.snake:getTail()
        if tail then
            local tx, ty = Effects.cellCenter(tail.col, tail.row)
            self.effects:addTrailPoint(tx, ty, trailColor, 11, 0.42)
        end
    end
end

function PlayState:_computeBoardBorderState()
    if not self.sim then
        return nil
    end
    if self.sim:isTimedMode() and self.sim.timeRemaining and self.sim.timeRemaining <= 10.0 then
        local pulse = 0.5 + 0.5 * math.sin(self.visualTime * 12.0)
        return { color = Config.COLORS.FOOD_STANDARD, width = 3.2, glowAlpha = 0.20 + pulse * 0.25 }
    elseif self.sim:isGhostProtected() then
        return { color = Config.COLORS.POWERUP_GHOST, width = 3.0, glowAlpha = 0.30 }
    elseif self.sim:isShieldInvulnerable() or self.sim.shieldActive then
        return { color = Config.COLORS.POWERUP_SHIELD, width = 2.8, glowAlpha = 0.26 }
    elseif self.sim.powerups:isActive("magnet") then
        return { color = Config.COLORS.POWERUP_MAGNET, width = 2.8, glowAlpha = 0.26 }
    elseif self.sim.powerups:isActive("double_score") then
        return { color = Config.COLORS.POWERUP_DOUBLE, width = 2.8, glowAlpha = 0.26 }
    elseif self.sim.powerups:isActive("slow") then
        return { color = Config.COLORS.POWERUP_SLOW, width = 2.8, glowAlpha = 0.24 }
    elseif self.sim.comboMultiplier >= 4 then
        return { color = Config.COLORS.FOOD_GOLDEN, width = 2.6, glowAlpha = 0.24 }
    end

    local settings = self.app.saveManager:getSettings()
    local skin = Progression.getSkin(settings.selectedSkin)
    return { color = skin.accent or Config.COLORS.BOARD_BORDER, width = 2.0, glowAlpha = 0.14 }
end

function PlayState:processEvents(events)
    if not events or #events == 0 then
        return
    end

    local audio = self.app.audioManager
    for _, ev in ipairs(events) do
        if ev.type == "eat_food" then
            local cx, cy = Effects.cellCenter(ev.col, ev.row)
            self.effects:emitBurst(cx, cy, Config.COLORS.FOOD_STANDARD, 16)
            local text = (ev.combo and ev.combo >= 2)
                and string.format("+%d  x%d!", ev.points, ev.combo)
                or string.format("+%d", ev.points)
            if ev.timeBonus and ev.timeBonus > 0 then
                text = text .. string.format(" +%ds", math.floor(ev.timeBonus))
            end
            local textColor = (ev.combo and ev.combo >= 3)
                and Config.COLORS.FOOD_GOLDEN
                or Config.COLORS.TEXT_PRIMARY
            self.effects:addFloatingText(cx, cy - 10, text, textColor)
            if ev.combo and ev.combo >= 3 then
                self.effects:triggerShake(0.14, 3.4)
            end
            if audio then
                local pitch = 1.0 + math.max(0, (ev.combo or 1) - 1) * 0.08
                audio:playSfx("eat", pitch)
                audio:vibrate(0.03)
            end
        elseif ev.type == "eat_golden" then
            local cx, cy = Effects.cellCenter(ev.col, ev.row)
            self.effects:emitBurst(cx, cy, Config.COLORS.FOOD_GOLDEN, 24)
            self.effects:emitRing(cx, cy, Config.COLORS.FOOD_GOLDEN, 50)
            local txt = string.format("+%d GOLD!", ev.points)
            if ev.timeBonus and ev.timeBonus > 0 then
                txt = txt .. string.format(" +%ds", math.floor(ev.timeBonus))
            end
            self.effects:addFloatingText(cx, cy - 12, txt, Config.COLORS.FOOD_GOLDEN)
            self.effects:triggerShake(0.16, 4.4)
            if audio then
                local pitch = 1.0 + math.max(0, (ev.combo or 1) - 1) * 0.05
                audio:playSfx("golden", pitch)
                audio:vibrate(0.04)
            end
        elseif ev.type == "magnet_pull" then
            local fx, fy = Effects.cellCenter(ev.fromCol, ev.fromRow)
            local tx, ty = Effects.cellCenter(ev.toCol, ev.toRow)
            local beamCol = ev.isGolden and Config.COLORS.FOOD_GOLDEN or Config.COLORS.POWERUP_MAGNET
            self.effects:addBeam(fx, fy, tx, ty, beamCol)
            self.effects:emitBurst(fx, fy, beamCol, 10)
        elseif ev.type == "teleport" then
            local fx, fy = Effects.cellCenter(ev.fromCol, ev.fromRow)
            local tx, ty = Effects.cellCenter(ev.toCol, ev.toRow)
            self.effects:emitBurst(fx, fy, Config.COLORS.PORTAL_A, 16)
            self.effects:emitRing(fx, fy, Config.COLORS.PORTAL_A, 42)
            self.effects:emitBurst(tx, ty, Config.COLORS.PORTAL_B, 18)
            self.effects:emitRing(tx, ty, Config.COLORS.PORTAL_B, 46)
            if audio then
                audio:playSfx("powerup", 1.35)
                audio:vibrate(0.03)
            end
        elseif ev.type == "shield_break" then
            local cx, cy = Effects.cellCenter(ev.col, ev.row)
            self.effects:emitBurst(cx, cy, Config.COLORS.POWERUP_SHIELD, 28)
            self.effects:emitRing(cx, cy, Config.COLORS.POWERUP_SHIELD, 64)
            self.effects:triggerFlash(Config.COLORS.POWERUP_SHIELD, 0.22, 0.30)
            self.effects:triggerShake(0.24, 6.5)
            self.effects:addFloatingText(cx, cy - 14, "SHIELD SAVED!", Config.COLORS.POWERUP_SHIELD)
            if audio then
                audio:playSfx("shrink", 1.25)
                audio:vibrate(0.06)
            end
        elseif ev.type == "pickup_powerup" then
            local cx, cy = Effects.cellCenter(ev.col, ev.row)
            local vis = POWERUP_VISUALS[ev.id] or { label = "POWER-UP!", color = Config.COLORS.TEXT_PRIMARY }
            local label = vis.label
            if ev.id == "shrink" and ev.removedSegments and ev.removedSegments > 0 then
                label = string.format("SHRINK -%d!", ev.removedSegments)
            end
            self.effects:emitBurst(cx, cy, vis.color, 22)
            self.effects:emitRing(cx, cy, vis.color, 54)
            self.effects:addFloatingText(cx, cy - 12, label, vis.color)
            if audio then
                audio:playSfx(ev.id == "shrink" and "shrink" or "powerup")
                audio:vibrate(0.04)
            end
        elseif ev.type == "game_over" then
            if ev.isWon then
                self.effects:triggerFlash(Config.COLORS.FOOD_GOLDEN, 0.30, 0.25)
                if audio then
                    audio:playSfx("win")
                    audio:vibrate(0.06)
                end
            else
                if ev.col and ev.row then
                    local cx, cy = Effects.cellCenter(ev.col, ev.row)
                    self.effects:emitBurst(cx, cy, Config.COLORS.FOOD_STANDARD, 32)
                    self.effects:emitRing(cx, cy, Config.COLORS.FOOD_STANDARD, 68)
                end
                self.effects:triggerFlash(Config.COLORS.FOOD_STANDARD, 0.35, 0.38)
                self.effects:triggerShake(0.35, 9.5)
                if audio then
                    audio:playSfx("gameover")
                    audio:vibrate(0.08)
                end
            end
        end
    end
end

function PlayState:_finalizeGameOver()
    local runSummary = self.sim:getRunSummary()
    local record = self.app.saveManager:recordRunResult(runSummary)
    self.app.saveManager:save()

    self.pendingGameOver = false
    self.hitStopTimer = 0

    self.app.stateManager:switch(self.app.states.gameover, {
        score = self.sim.score,
        highScore = self.app.saveManager:getHighScore(self.sim.mode),
        mode = self.sim.mode,
        map = self.sim.map,
        campaignLevel = self.sim.campaignLevel,
        isNewRecord = record.isNewRecord,
        isWon = self.sim.isWon,
        endReason = self.sim.endReason,
        coinsEarned = record.coinsEarned,
        newAchievements = record.newAchievements,
        completedQuests = record.completedQuests,
        maxCombo = runSummary.maxCombo,
        maxLength = runSummary.maxLength,
    })
end

function PlayState:update(dt)
    if not self.sim then
        return
    end

    local safeDt = (type(dt) == "number" and dt == dt and dt > 0) and math.min(dt, 0.25) or 0
    self.visualTime = self.visualTime + safeDt

    -- 1. Hit-Stop (0.35s çarpışma donması + ölüm animasyonu)
    if self.pendingGameOver then
        self.effects:update(safeDt)
        self.hitStopTimer = self.hitStopTimer - safeDt
        if self.hitStopTimer <= 0 then
            self:_finalizeGameOver()
        end
        return
    end

    -- 2. Başlangıç / Devam Geri Sayımı (3 - 2 - 1)
    if self.countdownTimer > 0 then
        self.countdownTimer = math.max(0, self.countdownTimer - safeDt)
        self.effects:update(safeDt)
        self.hud:update(safeDt, self.sim)

        local digit = math.ceil(self.countdownTimer / self.countdownStepSec)
        if digit ~= self.lastCountdownDigit then
            self.lastCountdownDigit = digit
            if self.app.audioManager then
                self.app.audioManager:playSfx("click", digit == 0 and 1.4 or 1.0)
            end
            if digit == 0 then
                self.goFlashTimer = 0.45
            end
        end
        return
    end

    if self.goFlashTimer > 0 then
        self.goFlashTimer = math.max(0, self.goFlashTimer - safeDt)
    end

    -- 3. Normal simülasyon adımı
    self.sim:update(dt)
    self:processEvents(self.sim:drainEvents())
    self:_updateTrail(safeDt)
    self.effects:update(safeDt)
    self.hud:update(safeDt, self.sim)

    if self.sim.isGameOver then
        if not self.sim.isWon and self.hitStopDuration > 0 then
            self.pendingGameOver = true
            self.hitStopTimer = self.hitStopDuration
        else
            self:_finalizeGameOver()
        end
    end
end

function PlayState:_drawCountdown(fonts)
    local board = Config.LAYOUT.BOARD
    local cx = board.x + board.width * 0.5
    local cy = board.y + board.height * 0.5

    if self.countdownTimer > 0 and self.countdownStepSec > 0 then
        local digit = math.max(1, math.ceil(self.countdownTimer / self.countdownStepSec))
        local frac = (self.countdownTimer % self.countdownStepSec) / self.countdownStepSec
        local scalePop = 0.85 + frac * 0.35

        -- Yarı saydam koyu cam halka
        love.graphics.setColor(0.04, 0.06, 0.10, 0.72)
        love.graphics.circle("fill", cx, cy, 58 * scalePop)
        love.graphics.setColor(Config.COLORS.SNAKE_HEAD[1], Config.COLORS.SNAKE_HEAD[2], Config.COLORS.SNAKE_HEAD[3], 0.90)
        love.graphics.setLineWidth(3)
        love.graphics.circle("line", cx, cy, 58 * scalePop)

        if fonts then fonts:set("title") end
        love.graphics.setColor(Config.COLORS.TEXT_PRIMARY)
        local font = love.graphics.getFont()
        local fh = font and font:getHeight() or 32
        love.graphics.printf(tostring(digit), cx - 60, cy - fh * 0.5, 120, "center")
    elseif self.goFlashTimer > 0 then
        local alpha = math.min(1, self.goFlashTimer / 0.45)
        if fonts then fonts:set("title") end
        love.graphics.setColor(Config.COLORS.FOOD_GOLDEN[1], Config.COLORS.FOOD_GOLDEN[2], Config.COLORS.FOOD_GOLDEN[3], alpha)
        love.graphics.printf("GO!", cx - 80, cy - 22, 160, "center")
    end
end

function PlayState:draw()
    love.graphics.setColor(Config.COLORS.BACKGROUND)
    love.graphics.rectangle("fill", 0, 0, Config.SCREEN.VIRTUAL_WIDTH, Config.SCREEN.VIRTUAL_HEIGHT)

    if not self.sim then
        return
    end

    local settings = self.app.saveManager:getSettings()
    local highScore = self.app.saveManager:getHighScore(self.sim.mode)
    local fonts = self.app.fonts

    self.hud:draw(self.sim, highScore, settings.controlMode, fonts)

    local shakeX, shakeY = self.effects:getShakeOffset()
    love.graphics.push()
    love.graphics.translate(shakeX, shakeY)

    local ghostProtected = self.sim:isGhostProtected()
    local ghostWarning = self.sim.ghostGraceActive or self.sim.powerups:isWarning("ghost")

    self.boardRenderer:draw(
        self.sim.board,
        self.sim.food,
        self.sim.bonusItem,
        self.visualTime,
        self:_computeBoardBorderState(),
        fonts
    )

    -- Neon iz yılanın altında çizilir
    self.effects:drawTrails()

    self.snakeRenderer:draw(self.sim.snake, self.sim.alpha, {
        elapsedTime = self.visualTime,
        ghostActive = ghostProtected,
        ghostWarning = ghostWarning,
        slowActive = self.sim.powerups:isActive("slow"),
        doubleActive = self.sim.powerups:isActive("double_score"),
        magnetActive = self.sim.powerups:isActive("magnet"),
        shieldActive = self.sim.shieldActive,
        shieldInvuln = self.sim:isShieldInvulnerable(),
        skinId = settings.selectedSkin,
        food = self.sim.food,
        bonusItem = self.sim.bonusItem,
    })
    self.effects:draw(fonts)
    self:_drawCountdown(fonts)

    love.graphics.pop()

    -- Ekran flaşı ve Toast bildirimleri (sarsıntı dışı)
    self.effects:drawOverlay(fonts)
end

function PlayState:keypressed(key)
    self.app.input:keypressed(key)
end

function PlayState:mousemoved(vx, vy)
    local settings = self.app.saveManager:getSettings()
    self.hud:pointerMoved(vx, vy, settings.controlMode)
end

function PlayState:mousepressed(vx, vy, button)
    if button ~= 1 then return end
    local settings = self.app.saveManager:getSettings()
    self.hud:pointerPressed(vx, vy, "mouse", settings.controlMode)
end

function PlayState:mousereleased(vx, vy, button)
    if button ~= 1 then return end
    local settings = self.app.saveManager:getSettings()
    self.hud:pointerReleased(vx, vy, "mouse", settings.controlMode)
end

function PlayState:touchpressed(id, vx, vy)
    local settings = self.app.saveManager:getSettings()
    if self.hud:pointerPressed(vx, vy, id, settings.controlMode) then
        return
    end
    self.app.input:touchpressed(id, vx, vy)
end

function PlayState:touchmoved(id, vx, vy)
    self.app.input:touchmoved(id, vx, vy)
end

function PlayState:touchreleased(id, vx, vy)
    local settings = self.app.saveManager:getSettings()
    self.hud:pointerReleased(vx, vy, id, settings.controlMode)
    self.app.input:touchreleased(id, vx, vy)
end

function PlayState:focus(focused)
    if not focused and self.sim and not self.sim.isGameOver and not self.pendingGameOver then
        self.app.stateManager:push(self.app.states.pause)
    end
end

return PlayState
