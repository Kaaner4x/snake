-- Faz 4: Ana Menü Ekranı (MenuState)
-- Mod (Arcade / Classic) ve Harita (Open / Box / Corridors / Cross) seçimi destekli.

local Config = require("src.config")
local Button = require("src.ui.button")
local Levels = require("src.game.levels")

local MenuState = {}
MenuState.__index = MenuState

local function playClick(app)
    if app and app.audioManager then
        app.audioManager:playSfx("click")
    end
end

function MenuState.new(app)
    local self = setmetatable({
        app = app,
        isOpaque = true,
        buttons = {},
    }, MenuState)

    local centerX = (Config.SCREEN.VIRTUAL_WIDTH - 260) / 2

    self.playBtn = Button.new({
        x = centerX,
        y = 390,
        width = 260,
        height = 58,
        label = "PLAY",
        bgColor = Config.COLORS.SNAKE_BODY,
        onClick = function()
            playClick(self.app)
            self.app.stateManager:switch(self.app.states.play)
        end,
    })

    self.modeBtn = Button.new({
        x = centerX,
        y = 468,
        width = 260,
        height = 50,
        label = "MODE: ARCADE",
        onClick = function()
            playClick(self.app)
            local s = self.app.saveManager:getSettings()
            s.selectedMode = (s.selectedMode == "arcade") and "classic" or "arcade"
            self.app.saveManager:save()
            self:refreshLabels()
        end,
    })

    self.mapBtn = Button.new({
        x = centerX,
        y = 534,
        width = 260,
        height = 50,
        label = "MAP: OPEN",
        onClick = function()
            local s = self.app.saveManager:getSettings()
            if s.selectedMode == "classic" then
                return
            end
            playClick(self.app)
            s.selectedMap = Levels.getNextMapId(s.selectedMap or "open")
            self.app.saveManager:save()
            self:refreshLabels()
        end,
    })

    self.settingsBtn = Button.new({
        x = centerX,
        y = 600,
        width = 260,
        height = 50,
        label = "SETTINGS",
        onClick = function()
            playClick(self.app)
            self.app.stateManager:push(self.app.states.settings)
        end,
    })

    self.buttons = { self.playBtn, self.modeBtn, self.mapBtn, self.settingsBtn }
    return self
end

function MenuState:refreshLabels()
    local s = self.app.saveManager:getSettings()
    local mode = s.selectedMode or Config.DEFAULT_MODE
    local map = (mode == "classic") and "open" or (s.selectedMap or "open")
    self.modeBtn.label = "MODE: " .. string.upper(mode)
    self.mapBtn.label = (mode == "classic")
        and "MAP: OPEN (CLASSIC)"
        or ("MAP: " .. string.upper(map))
end

function MenuState:enter()
    self:refreshLabels()
    self.app.input:resetTouch()
    self.app.input:setCallbacks(nil, function(action)
        if action == "confirm" then
            playClick(self.app)
            self.app.stateManager:switch(self.app.states.play)
        elseif action == "back" then
            if love and love.event then
                love.event.quit()
            end
        end
    end)
    for _, btn in ipairs(self.buttons) do
        btn:reset()
    end
end

function MenuState:resume()
    self:enter()
end

function MenuState:exit()
    self.app.input:setCallbacks(nil, nil)
end

function MenuState:draw()
    local w = Config.SCREEN.VIRTUAL_WIDTH
    local settings = self.app.saveManager:getSettings()
    local mode = settings.selectedMode or Config.DEFAULT_MODE
    local best = self.app.saveManager:getHighScore(mode)
    local fonts = self.app.fonts

    love.graphics.setColor(Config.COLORS.BACKGROUND)
    love.graphics.rectangle("fill", 0, 0, w, Config.SCREEN.VIRTUAL_HEIGHT)

    if fonts then fonts:set("title") end
    love.graphics.setColor(Config.COLORS.SNAKE_HEAD)
    love.graphics.printf("ADVANCED SNAKE", 0, 175, w, "center")

    if fonts then fonts:set("body") end
    love.graphics.setColor(Config.COLORS.TEXT_MUTED)
    love.graphics.printf("Arcade Edition  v" .. Config.VERSION, 0, 228, w, "center")

    if fonts then fonts:set("heading") end
    love.graphics.setColor(Config.COLORS.FOOD_GOLDEN)
    love.graphics.printf(
        string.format("BEST (%s): %d", string.upper(mode), best),
        0,
        295,
        w,
        "center"
    )

    local btnFont = fonts and fonts:get("button") or nil
    for _, btn in ipairs(self.buttons) do
        btn:draw(btnFont)
    end

    if fonts then fonts:set("small") end
    love.graphics.setColor(Config.COLORS.TEXT_MUTED)
    love.graphics.printf("ENTER / SPACE: Play  |  ESC: Quit", 0, 860, w, "center")
end

function MenuState:keypressed(key)
    self.app.input:keypressed(key)
end

function MenuState:mousemoved(vx, vy)
    for _, btn in ipairs(self.buttons) do
        btn:pointerMoved(vx, vy)
    end
end

function MenuState:mousepressed(vx, vy, button)
    if button ~= 1 then return end
    for _, btn in ipairs(self.buttons) do
        if btn:pointerPressed(vx, vy, "mouse") then break end
    end
end

function MenuState:mousereleased(vx, vy, button)
    if button ~= 1 then return end
    for _, btn in ipairs(self.buttons) do
        if btn:pointerReleased(vx, vy, "mouse") then break end
    end
end

function MenuState:touchpressed(id, vx, vy)
    for _, btn in ipairs(self.buttons) do
        if btn:pointerPressed(vx, vy, id) then break end
    end
end

function MenuState:touchreleased(id, vx, vy)
    for _, btn in ipairs(self.buttons) do
        if btn:pointerReleased(vx, vy, id) then break end
    end
end

return MenuState
