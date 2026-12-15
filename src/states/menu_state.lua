-- Faz 3: Ana Menü Ekranı İskeleti (MenuState)

local Config = require("src.config")
local Button = require("src.ui.button")

local MenuState = {}
MenuState.__index = MenuState

function MenuState.new(app)
    local self = setmetatable({
        app = app,
        isOpaque = true,
        buttons = {},
    }, MenuState)

    local centerX = (Config.SCREEN.VIRTUAL_WIDTH - 240) / 2
    self.buttons = {
        Button.new({
            x = centerX,
            y = 430,
            width = 240,
            height = 56,
            label = "PLAY",
            bgColor = Config.COLORS.SNAKE_BODY,
            onClick = function()
                self.app.stateManager:switch(self.app.states.play)
            end,
        }),
        Button.new({
            x = centerX,
            y = 506,
            width = 240,
            height = 52,
            label = "SETTINGS",
            onClick = function()
                self.app.stateManager:push(self.app.states.settings)
            end,
        }),
    }

    return self
end

function MenuState:enter()
    self.app.input:resetTouch()
    self.app.input:setCallbacks(nil, function(action)
        if action == "confirm" then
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

    love.graphics.setColor(Config.COLORS.BACKGROUND)
    love.graphics.rectangle("fill", 0, 0, w, Config.SCREEN.VIRTUAL_HEIGHT)

    love.graphics.setColor(Config.COLORS.SNAKE_HEAD)
    love.graphics.printf("ADVANCED SNAKE", 0, 210, w, "center")

    love.graphics.setColor(Config.COLORS.TEXT_MUTED)
    love.graphics.printf("Phase 3 Architecture Skeleton (v" .. Config.VERSION .. ")", 0, 245, w, "center")
    love.graphics.printf(
        string.format("MODE: %s  |  BEST: %d", string.upper(mode), best),
        0,
        320,
        w,
        "center"
    )

    for _, btn in ipairs(self.buttons) do
        btn:draw()
    end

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
