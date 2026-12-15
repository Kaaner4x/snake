-- Faz 3: Duraklatma Ekranı İskeleti (PauseState — PlayState üstünde overlay)

local Config = require("src.config")
local Button = require("src.ui.button")

local PauseState = {}
PauseState.__index = PauseState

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
                local playState = self.app.states.play
                local mode = playState and playState.sim and playState.sim.mode or nil
                self.app.stateManager:switch(playState, mode and { mode = mode } or nil)
            end,
        }),
        Button.new({
            x = centerX,
            y = 526,
            width = 240,
            height = 52,
            label = "MAIN MENU",
            onClick = function()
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

    love.graphics.setColor(0, 0, 0, 0.65)
    love.graphics.rectangle("fill", 0, 0, w, h)

    love.graphics.setColor(Config.COLORS.TEXT_PRIMARY)
    love.graphics.printf("PAUSED", 0, 310, w, "center")

    for _, btn in ipairs(self.buttons) do
        btn:draw()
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
