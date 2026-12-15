-- Faz 3: Oyun Sonu Ekranı İskeleti (GameOverState)

local Config = require("src.config")
local Button = require("src.ui.button")

local GameOverState = {}
GameOverState.__index = GameOverState

function GameOverState.new(app)
    local self = setmetatable({
        app = app,
        isOpaque = true,
        result = {},
        buttons = {},
    }, GameOverState)

    local centerX = (Config.SCREEN.VIRTUAL_WIDTH - 240) / 2
    self.buttons = {
        Button.new({
            x = centerX,
            y = 470,
            width = 240,
            height = 54,
            label = "PLAY AGAIN",
            bgColor = Config.COLORS.SNAKE_BODY,
            onClick = function()
                local mode = self.result and self.result.mode or nil
                self.app.stateManager:switch(self.app.states.play, mode and { mode = mode } or nil)
            end,
        }),
        Button.new({
            x = centerX,
            y = 540,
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

function GameOverState:enter(params)
    self.result = params or {}
    self.app.input:resetTouch()
    self.app.input:setCallbacks(nil, function(action)
        if action == "confirm" then
            local mode = self.result and self.result.mode or nil
            self.app.stateManager:switch(self.app.states.play, mode and { mode = mode } or nil)
        elseif action == "back" then
            self.app.stateManager:switch(self.app.states.menu)
        end
    end)
    for _, btn in ipairs(self.buttons) do
        btn:reset()
    end
end

function GameOverState:exit()
    self.app.input:setCallbacks(nil, nil)
end

function GameOverState:draw()
    local w = Config.SCREEN.VIRTUAL_WIDTH
    local h = Config.SCREEN.VIRTUAL_HEIGHT

    love.graphics.setColor(Config.COLORS.BACKGROUND)
    love.graphics.rectangle("fill", 0, 0, w, h)

    local title = self.result.isWon and "YOU WIN!" or "GAME OVER"
    love.graphics.setColor(self.result.isWon and Config.COLORS.FOOD_GOLDEN or Config.COLORS.FOOD_STANDARD)
    love.graphics.printf(title, 0, 240, w, "center")

    love.graphics.setColor(Config.COLORS.TEXT_PRIMARY)
    love.graphics.printf(string.format("SCORE: %d", self.result.score or 0), 0, 310, w, "center")
    love.graphics.printf(string.format("BEST: %d", self.result.highScore or 0), 0, 345, w, "center")

    if self.result.isNewRecord then
        love.graphics.setColor(Config.COLORS.FOOD_GOLDEN)
        love.graphics.printf("NEW HIGH SCORE!", 0, 385, w, "center")
    end

    for _, btn in ipairs(self.buttons) do
        btn:draw()
    end
end

function GameOverState:keypressed(key)
    self.app.input:keypressed(key)
end

function GameOverState:mousemoved(vx, vy)
    for _, btn in ipairs(self.buttons) do
        btn:pointerMoved(vx, vy)
    end
end

function GameOverState:mousepressed(vx, vy, button)
    if button ~= 1 then return end
    for _, btn in ipairs(self.buttons) do
        if btn:pointerPressed(vx, vy, "mouse") then break end
    end
end

function GameOverState:mousereleased(vx, vy, button)
    if button ~= 1 then return end
    for _, btn in ipairs(self.buttons) do
        if btn:pointerReleased(vx, vy, "mouse") then break end
    end
end

function GameOverState:touchpressed(id, vx, vy)
    for _, btn in ipairs(self.buttons) do
        if btn:pointerPressed(vx, vy, id) then break end
    end
end

function GameOverState:touchreleased(id, vx, vy)
    for _, btn in ipairs(self.buttons) do
        if btn:pointerReleased(vx, vy, id) then break end
    end
end

return GameOverState
