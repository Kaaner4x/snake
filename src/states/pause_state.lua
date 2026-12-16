-- Faz 4: Duraklatma Ekranı (PauseState — PlayState üstünde overlay)

local Config = require("src.config")
local Button = require("src.ui.button")

local PauseState = {}
PauseState.__index = PauseState

local function playClick(app)
    if app and app.audioManager then
        app.audioManager:playSfx("click")
    end
end

function PauseState.new(app)
    local self = setmetatable({
        app = app,
        isOpaque = false,
        buttons = {},
    }, PauseState)

    local centerX = (Config.SCREEN.VIRTUAL_WIDTH - 240) / 2
    self.buttons = {
        Button.new({
            x = centerX,
            y = 390,
            width = 240,
            height = 52,
            label = "RESUME",
            bgColor = Config.COLORS.SNAKE_BODY,
            onClick = function()
                playClick(self.app)
                self.app.stateManager:pop()
            end,
        }),
        Button.new({
            x = centerX,
            y = 458,
            width = 240,
            height = 52,
            label = "RESTART",
            onClick = function()
                playClick(self.app)
                local playState = self.app.states.play
                local sim = playState and playState.sim
                local params = sim and { mode = sim.mode, map = sim.map } or nil
                self.app.stateManager:switch(playState, params)
            end,
        }),
        Button.new({
            x = centerX,
            y = 526,
            width = 240,
            height = 52,
            label = "MAIN MENU",
            onClick = function()
                playClick(self.app)
                self.app.stateManager:switch(self.app.states.menu)
            end,
        }),
    }

    return self
end

function PauseState:enter()
    self.app.input:resetTouch()
    self.app.input:setCallbacks(nil, function(action)
        if action == "pause" or action == "back" or action == "confirm" then
            playClick(self.app)
            self.app.stateManager:pop()
        end
    end)
    for _, btn in ipairs(self.buttons) do
        btn:reset()
    end
end

function PauseState:exit()
    self.app.input:setCallbacks(nil, nil)
end

function PauseState:draw()
    local w = Config.SCREEN.VIRTUAL_WIDTH
    local h = Config.SCREEN.VIRTUAL_HEIGHT
    local fonts = self.app.fonts

    love.graphics.setColor(0, 0, 0, 0.72)
    love.graphics.rectangle("fill", 0, 0, w, h)

    if fonts then fonts:set("title") end
    love.graphics.setColor(Config.COLORS.TEXT_PRIMARY)
    love.graphics.printf("PAUSED", 0, 295, w, "center")

    local btnFont = fonts and fonts:get("button") or nil
    for _, btn in ipairs(self.buttons) do
        btn:draw(btnFont)
    end
end

function PauseState:keypressed(key)
    self.app.input:keypressed(key)
end

function PauseState:mousemoved(vx, vy)
    for _, btn in ipairs(self.buttons) do
        btn:pointerMoved(vx, vy)
    end
end

function PauseState:mousepressed(vx, vy, button)
    if button ~= 1 then return end
    for _, btn in ipairs(self.buttons) do
        if btn:pointerPressed(vx, vy, "mouse") then break end
    end
end

function PauseState:mousereleased(vx, vy, button)
    if button ~= 1 then return end
    for _, btn in ipairs(self.buttons) do
        if btn:pointerReleased(vx, vy, "mouse") then break end
    end
end

function PauseState:touchpressed(id, vx, vy)
    for _, btn in ipairs(self.buttons) do
        if btn:pointerPressed(vx, vy, id) then break end
    end
end

function PauseState:touchreleased(id, vx, vy)
    for _, btn in ipairs(self.buttons) do
        if btn:pointerReleased(vx, vy, id) then break end
    end
end

return PauseState
