-- Faz 4: Ayarlar Ekranı (SettingsState)

local Config = require("src.config")
local Button = require("src.ui.button")

local SettingsState = {}
SettingsState.__index = SettingsState

local function playClick(app)
    if app and app.audioManager then
        app.audioManager:playSfx("click")
    end
end

function SettingsState.new(app)
    local self = setmetatable({
        app = app,
        isOpaque = true,
        buttons = {},
    }, SettingsState)

    local centerX = (Config.SCREEN.VIRTUAL_WIDTH - 280) / 2

    self.sfxBtn = Button.new({
        x = centerX,
        y = 300,
        width = 280,
        height = 50,
        label = "SFX: ON",
        onClick = function()
            local s = self.app.saveManager:getSettings()
            s.sfx = not s.sfx
            self.app.audioManager:syncFromSettings(s)
            self.app.saveManager:save()
            self:refreshLabels()
            playClick(self.app)
        end,
    })

    self.musicBtn = Button.new({
        x = centerX,
        y = 366,
        width = 280,
        height = 50,
        label = "MUSIC: ON",
        onClick = function()
            playClick(self.app)
            local s = self.app.saveManager:getSettings()
            s.music = not s.music
            self.app.audioManager:syncFromSettings(s)
            self.app.saveManager:save()
            self:refreshLabels()
        end,
    })

    self.vibrationBtn = Button.new({
        x = centerX,
        y = 432,
        width = 280,
        height = 50,
        label = "VIBRATION: ON",
        onClick = function()
            playClick(self.app)
            local s = self.app.saveManager:getSettings()
            s.vibration = not s.vibration
            self.app.audioManager:syncFromSettings(s)
            self.app.saveManager:save()
            self:refreshLabels()
        end,
    })

    self.controlBtn = Button.new({
        x = centerX,
        y = 498,
        width = 280,
        height = 50,
        label = "CONTROL: SWIPE",
        onClick = function()
            playClick(self.app)
            local s = self.app.saveManager:getSettings()
            s.controlMode = (s.controlMode == "swipe") and "dpad" or "swipe"
            self.app.input:setControlMode(s.controlMode)
            self.app.saveManager:save()
            self:refreshLabels()
        end,
    })

    self.backBtn = Button.new({
        x = centerX,
        y = 590,
        width = 280,
        height = 52,
        label = "BACK",
        onClick = function()
            playClick(self.app)
            self.app.stateManager:pop()
        end,
    })

    self.buttons = { self.sfxBtn, self.musicBtn, self.vibrationBtn, self.controlBtn, self.backBtn }
    return self
end

function SettingsState:refreshLabels()
    local s = self.app.saveManager:getSettings()
    self.sfxBtn.label = "SFX: " .. (s.sfx and "ON" or "OFF")
    self.musicBtn.label = "MUSIC: " .. (s.music and "ON" or "OFF")
    self.vibrationBtn.label = "VIBRATION: " .. (s.vibration and "ON" or "OFF")
    self.controlBtn.label = "CONTROL: " .. string.upper(s.controlMode or "swipe")
end

function SettingsState:enter()
    self:refreshLabels()
    self.app.input:resetTouch()
    self.app.input:setCallbacks(nil, function(action)
        if action == "back" then
            playClick(self.app)
            self.app.stateManager:pop()
        end
    end)
    for _, btn in ipairs(self.buttons) do
        btn:reset()
    end
end

function SettingsState:exit()
    self.app.input:setCallbacks(nil, nil)
end

function SettingsState:draw()
    local w = Config.SCREEN.VIRTUAL_WIDTH
    local h = Config.SCREEN.VIRTUAL_HEIGHT
    local fonts = self.app.fonts

    love.graphics.setColor(Config.COLORS.BACKGROUND)
    love.graphics.rectangle("fill", 0, 0, w, h)

    if fonts then fonts:set("title") end
    love.graphics.setColor(Config.COLORS.TEXT_PRIMARY)
    love.graphics.printf("SETTINGS", 0, 195, w, "center")

    local btnFont = fonts and fonts:get("button") or nil
    for _, btn in ipairs(self.buttons) do
        btn:draw(btnFont)
    end
end

function SettingsState:keypressed(key)
    self.app.input:keypressed(key)
end

function SettingsState:mousemoved(vx, vy)
    for _, btn in ipairs(self.buttons) do
        btn:pointerMoved(vx, vy)
    end
end

function SettingsState:mousepressed(vx, vy, button)
    if button ~= 1 then return end
    for _, btn in ipairs(self.buttons) do
        if btn:pointerPressed(vx, vy, "mouse") then break end
    end
end

function SettingsState:mousereleased(vx, vy, button)
    if button ~= 1 then return end
    for _, btn in ipairs(self.buttons) do
        if btn:pointerReleased(vx, vy, "mouse") then break end
    end
end

function SettingsState:touchpressed(id, vx, vy)
    for _, btn in ipairs(self.buttons) do
        if btn:pointerPressed(vx, vy, id) then break end
    end
end

function SettingsState:touchreleased(id, vx, vy)
    for _, btn in ipairs(self.buttons) do
        if btn:pointerReleased(vx, vy, id) then break end
    end
end

return SettingsState
