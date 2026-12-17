-- Faz 5: İnce Giriş Noktası (main.lua)
-- Yalnızca yöneticileri başlatır ve LÖVE callback'lerini ilgili katmanlara iletir.

local Config = require("src.config")
local StateManager = require("src.core.state_manager")
local Viewport = require("src.core.viewport")
local Input = require("src.core.input")
local SaveManager = require("src.core.save_manager")
local AudioManager = require("src.core.audio_manager")
local FontManager = require("src.core.font_manager")

local MenuState = require("src.states.menu_state")
local PlayState = require("src.states.play_state")
local PauseState = require("src.states.pause_state")
local GameOverState = require("src.states.gameover_state")
local SettingsState = require("src.states.settings_state")
local SkinsState = require("src.states.skins_state")
local QuestsState = require("src.states.quests_state")
local StatsState = require("src.states.stats_state")
local CardSelectState = require("src.states.card_select_state")
local ShaderManager = require("src.render.shader_manager")

local app = {}

function love.load()
    app.viewport = Viewport.new(Config.SCREEN.VIRTUAL_WIDTH, Config.SCREEN.VIRTUAL_HEIGHT)
    app.viewport:update()

    app.fonts = FontManager.new()
    app.fonts:load()

    app.shaderManager = ShaderManager.new()

    app.saveManager = SaveManager.new()
    app.saveManager:load()

    app.audioManager = AudioManager.new()
    app.audioManager:loadDefaultAudio()
    app.audioManager:syncFromSettings(app.saveManager:getSettings())
    app.audioManager:playMusic("bgm")

    app.input = Input.new({
        controlMode = app.saveManager:getSettings().controlMode,
    })

    app.stateManager = StateManager.new()
    app.states = {
        menu = MenuState.new(app),
        play = PlayState.new(app),
        pause = PauseState.new(app),
        gameover = GameOverState.new(app),
        settings = SettingsState.new(app),
        skins = SkinsState.new(app),
        quests = QuestsState.new(app),
        stats = StatsState.new(app),
        card_select = CardSelectState.new(app),
    }

    app.stateManager:switch(app.states.menu)
end

function love.update(dt)
    if app.shaderManager then
        app.shaderManager:update(dt)
    end
    app.stateManager:update(dt)
end

function love.draw()
    local usingShader = app.shaderManager and app.shaderManager:beginScene()
    if not usingShader then
        love.graphics.clear(0.04, 0.05, 0.07, 1.0)
    end
    app.viewport:beginDraw()
    app.stateManager:draw()
    app.viewport:endDraw()
    if usingShader then
        app.shaderManager:endScene()
    end
end

function love.resize(w, h)
    app.viewport:update(w, h)
    app.stateManager:resize(w, h)
end

function love.keypressed(key)
    app.stateManager:keypressed(key)
end

function love.keyreleased(key)
    app.stateManager:keyreleased(key)
end

function love.mousepressed(x, y, button, istouch)
    if istouch then return end
    local vx, vy = app.viewport:toVirtual(x, y)
    app.stateManager:mousepressed(vx, vy, button)
end

function love.mousemoved(x, y, dx, dy, istouch)
    if istouch then return end
    local vx, vy = app.viewport:toVirtual(x, y)
    local scale = app.viewport.scale
    local vdx = (scale and scale > 0) and (dx / scale) or dx
    local vdy = (scale and scale > 0) and (dy / scale) or dy
    app.stateManager:mousemoved(vx, vy, vdx, vdy)
end

function love.mousereleased(x, y, button, istouch)
    if istouch then return end
    local vx, vy = app.viewport:toVirtual(x, y)
    app.stateManager:mousereleased(vx, vy, button)
end

function love.touchpressed(id, x, y)
    local vx, vy = app.viewport:toVirtual(x, y)
    app.stateManager:touchpressed(id, vx, vy)
end

function love.touchmoved(id, x, y)
    local vx, vy = app.viewport:toVirtual(x, y)
    app.stateManager:touchmoved(id, vx, vy)
end

function love.touchreleased(id, x, y)
    local vx, vy = app.viewport:toVirtual(x, y)
    app.stateManager:touchreleased(id, vx, vy)
end

function love.focus(focused)
    app.stateManager:focus(focused)
end

function love.lowmemory()
    app.stateManager:lowmemory()
    collectgarbage("collect")
end

function love.quit()
    app.stateManager:quit()
    if app.saveManager then
        app.saveManager:save()
    end
end
