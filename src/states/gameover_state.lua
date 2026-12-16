-- Faz 4: Oyun Sonu Ekranı (GameOverState)

local Config = require("src.config")
local Button = require("src.ui.button")

local GameOverState = {}
GameOverState.__index = GameOverState

local REASON_LABELS = {
    wall = "WALL COLLISION",
    obstacle = "OBSTACLE HIT",
    self = "SELF COLLISION",
    won = "BOARD CLEARED!",
}

local function playClick(app)
    if app and app.audioManager then
        app.audioManager:playSfx("click")
    end
end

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
                playClick(self.app)
                local params = nil
                if self.result and (self.result.mode or self.result.map) then
                    params = { mode = self.result.mode, map = self.result.map }
                end
                self.app.stateManager:switch(self.app.states.play, params)
            end,
        }),
        Button.new({
            x = centerX,
            y = 540,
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

function GameOverState:enter(params)
    self.result = params or {}
    self.app.input:resetTouch()
    self.app.input:setCallbacks(nil, function(action)
        if action == "confirm" then
            playClick(self.app)
            local nextParams = nil
            if self.result and (self.result.mode or self.result.map) then
                nextParams = { mode = self.result.mode, map = self.result.map }
            end
            self.app.stateManager:switch(self.app.states.play, nextParams)
        elseif action == "back" then
            playClick(self.app)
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
    local fonts = self.app.fonts

    love.graphics.setColor(Config.COLORS.BACKGROUND)
    love.graphics.rectangle("fill", 0, 0, w, h)

    local title = self.result.isWon and "YOU WIN!" or "GAME OVER"
    if fonts then fonts:set("title") end
    love.graphics.setColor(self.result.isWon and Config.COLORS.FOOD_GOLDEN or Config.COLORS.FOOD_STANDARD)
    love.graphics.printf(title, 0, 200, w, "center")

    local reasonText = REASON_LABELS[self.result.endReason]
    if reasonText then
        if fonts then fonts:set("body") end
        love.graphics.setColor(Config.COLORS.TEXT_MUTED)
        love.graphics.printf(reasonText, 0, 250, w, "center")
    end

    if fonts then fonts:set("heading") end
    love.graphics.setColor(Config.COLORS.TEXT_PRIMARY)
    love.graphics.printf(string.format("SCORE: %d", self.result.score or 0), 0, 300, w, "center")
    love.graphics.printf(string.format("BEST: %d", self.result.highScore or 0), 0, 336, w, "center")

    if fonts then fonts:set("small") end
    love.graphics.setColor(Config.COLORS.TEXT_MUTED)
    love.graphics.printf(
        string.format("%s  |  %s", string.upper(self.result.mode or Config.DEFAULT_MODE), string.upper(self.result.map or "open")),
        0,
        378,
        w,
        "center"
    )

    if self.result.isNewRecord then
        if fonts then fonts:set("heading") end
        love.graphics.setColor(Config.COLORS.FOOD_GOLDEN)
        love.graphics.printf("NEW HIGH SCORE!", 0, 412, w, "center")
    end

    local btnFont = fonts and fonts:get("button") or nil
    for _, btn in ipairs(self.buttons) do
        btn:draw(btnFont)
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
