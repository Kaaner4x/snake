-- Faz 3: Oyun Ekranı İskeleti (PlayState)
-- Fixed Timestep simülasyonunu sürer; çizimi src/render/ modüllerine delege eder.

local Config = require("src.config")
local Simulation = require("src.game.simulation")
local BoardRenderer = require("src.render.board_renderer")
local SnakeRenderer = require("src.render.snake_renderer")
local Effects = require("src.render.effects")
local Hud = require("src.render.hud")

local PlayState = {}
PlayState.__index = PlayState

function PlayState.new(app)
    return setmetatable({
        app = app,
        isOpaque = true,
        sim = nil,
        boardRenderer = BoardRenderer.new(),
        snakeRenderer = SnakeRenderer.new(),
        effects = Effects.new(),
        hud = Hud.new(),
    }, PlayState)
end

function PlayState:bindInput()
    local settings = self.app.saveManager:getSettings()
    self.app.input:setControlMode(settings.controlMode)
    self.app.input:resetTouch()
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
    local rng = (love and love.math and love.math.random) or math.random

    self.sim = Simulation.new({
        mode = mode,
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
end

function PlayState:update(dt)
    if not self.sim then
        return
    end

    self.sim:update(dt)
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

    self.hud:draw(self.sim, highScore, settings.controlMode)
    self.boardRenderer:draw(self.sim.board, self.sim.food)
    self.snakeRenderer:draw(self.sim.snake, self.sim.alpha)
    self.effects:draw()
end

function PlayState:keypressed(key)
    self.app.input:keypressed(key)
end

function PlayState:touchpressed(id, vx, vy)
    self.app.input:touchpressed(id, vx, vy)
end

function PlayState:touchmoved(id, vx, vy)
    self.app.input:touchmoved(id, vx, vy)
end

function PlayState:touchreleased(id, vx, vy)
    self.app.input:touchreleased(id, vx, vy)
end

function PlayState:focus(focused)
    if not focused and self.sim and not self.sim.isGameOver then
        self.app.stateManager:push(self.app.states.pause)
    end
end

return PlayState
