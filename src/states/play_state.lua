-- Faz 4: Oyun Ekranı (PlayState)
-- Simülasyon olaylarını parçacık, ekran sarsıntısı, yüzen metin, ses ve titreşime bağlar;
-- HUD Pause butonu + Swipe + D-Pad kontrollerini yönetir.

local Config = require("src.config")
local Simulation = require("src.game.simulation")
local BoardRenderer = require("src.render.board_renderer")
local SnakeRenderer = require("src.render.snake_renderer")
local Effects = require("src.render.effects")
local Hud = require("src.render.hud")

local PlayState = {}
PlayState.__index = PlayState

local POWERUP_VISUALS = {
    ghost = { label = "GHOST!", color = Config.COLORS.POWERUP_GHOST },
    slow = { label = "SLOW-MO!", color = Config.COLORS.POWERUP_SLOW },
    double_score = { label = "2X SCORE!", color = Config.COLORS.POWERUP_DOUBLE },
    shrink = { label = "SHRINK!", color = Config.COLORS.POWERUP_SHRINK },
}

function PlayState.new(app)
    local self = setmetatable({
        app = app,
        isOpaque = true,
        sim = nil,
        boardRenderer = BoardRenderer.new(),
        snakeRenderer = SnakeRenderer.new(),
        effects = Effects.new(),
        hud = nil,
    }, PlayState)

    self.hud = Hud.new({
        onPause = function()
            if self.sim and not self.sim.isGameOver then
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

function PlayState:bindInput()
    local settings = self.app.saveManager:getSettings()
    self.app.input:setControlMode(settings.controlMode)
    self.app.input:resetTouch()
    self.hud:resetInputs()
    self.app.input:setCallbacks(
        function(dir)
            if self.sim then
                self.sim:enqueueDirection(dir)
            end
        end,
        function(action)
            if action == "pause" or action == "back" then
                self.app.stateManager:push(self.app.states.pause)
            end
        end
    )
end

function PlayState:enter(params)
    local settings = self.app.saveManager:getSettings()
    local mode = (params and params.mode) or settings.selectedMode or Config.DEFAULT_MODE
    local map = (params and params.map) or settings.selectedMap or "open"
    local rng = (love and love.math and love.math.random) or math.random

    self.sim = Simulation.new({
        mode = mode,
        map = map,
        rng = rng,
    })
    self.effects:clear()
    self:bindInput()
end

function PlayState:resume()
    self:bindInput()
end

function PlayState:exit()
    self.app.input:resetTouch()
    self.app.input:setCallbacks(nil, nil)
    self.hud:resetInputs()
end

function PlayState:processEvents(events)
    if not events or #events == 0 then
        return
    end

    local audio = self.app.audioManager
    for _, ev in ipairs(events) do
        if ev.type == "eat_food" then
            local cx, cy = Effects.cellCenter(ev.col, ev.row)
            self.effects:emitBurst(cx, cy, Config.COLORS.FOOD_STANDARD, 14)
            local text = (ev.combo and ev.combo >= 2)
                and string.format("+%d  x%d!", ev.points, ev.combo)
                or string.format("+%d", ev.points)
            local textColor = (ev.combo and ev.combo >= 3)
                and Config.COLORS.FOOD_GOLDEN
                or Config.COLORS.TEXT_PRIMARY
            self.effects:addFloatingText(cx, cy - 10, text, textColor)
            if ev.combo and ev.combo >= 3 then
                self.effects:triggerShake(0.14, 3.2)
            end
            if audio then
                local pitch = 1.0 + math.max(0, (ev.combo or 1) - 1) * 0.08
                audio:playSfx("eat", pitch)
                audio:vibrate(0.03)
            end
        elseif ev.type == "eat_golden" then
            local cx, cy = Effects.cellCenter(ev.col, ev.row)
            self.effects:emitBurst(cx, cy, Config.COLORS.FOOD_GOLDEN, 22)
            self.effects:emitRing(cx, cy, Config.COLORS.FOOD_GOLDEN, 48)
            self.effects:addFloatingText(cx, cy - 12, string.format("+%d GOLD!", ev.points), Config.COLORS.FOOD_GOLDEN)
            self.effects:triggerShake(0.16, 4.2)
            if audio then
                local pitch = 1.0 + math.max(0, (ev.combo or 1) - 1) * 0.05
                audio:playSfx("golden", pitch)
                audio:vibrate(0.04)
            end
        elseif ev.type == "pickup_powerup" then
            local cx, cy = Effects.cellCenter(ev.col, ev.row)
            local vis = POWERUP_VISUALS[ev.id] or { label = "POWER-UP!", color = Config.COLORS.TEXT_PRIMARY }
            local label = vis.label
            if ev.id == "shrink" and ev.removedSegments and ev.removedSegments > 0 then
                label = string.format("SHRINK -%d!", ev.removedSegments)
            end
            self.effects:emitBurst(cx, cy, vis.color, 20)
            self.effects:emitRing(cx, cy, vis.color, 52)
            self.effects:addFloatingText(cx, cy - 12, label, vis.color)
            if audio then
                audio:playSfx(ev.id == "shrink" and "shrink" or "powerup")
                audio:vibrate(0.04)
            end
        elseif ev.type == "game_over" then
            if ev.isWon then
                if audio then
                    audio:playSfx("win")
                    audio:vibrate(0.06)
                end
            else
                if ev.col and ev.row then
                    local cx, cy = Effects.cellCenter(ev.col, ev.row)
                    self.effects:emitBurst(cx, cy, Config.COLORS.FOOD_STANDARD, 24)
                end
                self.effects:triggerShake(0.24, 7.5)
                if audio then
                    audio:playSfx("gameover")
                    audio:vibrate(0.08)
                end
            end
        end
    end
end

function PlayState:update(dt)
    if not self.sim then
        return
    end

    self.sim:update(dt)
    self:processEvents(self.sim:drainEvents())
    self.effects:update(dt)

    if self.sim.isGameOver then
        local isNewRecord = self.app.saveManager:setHighScore(self.sim.mode, self.sim.score)
        if isNewRecord then
            self.app.saveManager:save()
        end
        self.app.stateManager:switch(self.app.states.gameover, {
            score = self.sim.score,
            highScore = self.app.saveManager:getHighScore(self.sim.mode),
            mode = self.sim.mode,
            map = self.sim.map,
            isNewRecord = isNewRecord,
            isWon = self.sim.isWon,
            endReason = self.sim.endReason,
        })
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
        self.sim.elapsedTime,
        ghostProtected,
        fonts
    )
    self.snakeRenderer:draw(self.sim.snake, self.sim.alpha, {
        elapsedTime = self.sim.elapsedTime,
        ghostActive = ghostProtected,
        ghostWarning = ghostWarning,
        slowActive = self.sim.powerups:isActive("slow"),
        doubleActive = self.sim.powerups:isActive("double_score"),
        food = self.sim.food,
        bonusItem = self.sim.bonusItem,
    })
    self.effects:draw(fonts)

    love.graphics.pop()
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
    if not focused and self.sim and not self.sim.isGameOver then
        self.app.stateManager:push(self.app.states.pause)
    end
end

return PlayState
