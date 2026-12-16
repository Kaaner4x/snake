-- Modern Duraklatma Ekranı (PauseState — PlayState üstünde cam efektli overlay)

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

    local centerX = (Config.SCREEN.VIRTUAL_WIDTH - 250) / 2
    self.buttons = {
        Button.new({
            x = centerX,
            y = 390,
            width = 250,
            height = 54,
            label = "RESUME",
            bgColor = Config.COLORS.SNAKE_BODY,
            accentColor = Config.COLORS.SNAKE_HEAD,
            active = true,
            onClick = function()
                playClick(self.app)
                self.app.stateManager:pop()
            end,
        }),
        Button.new({
            x = centerX,
            y = 462,
            width = 250,
            height = 52,
            label = "RESTART",
            onClick = function()
                playClick(self.app)
                local playState = self.app.states.play
                local sim = playState and playState.sim
                local params = sim and {
                    mode = sim.mode,
                    map = sim.map,
                    campaignLevel = sim.campaignLevel,
                } or nil
                self.app.stateManager:switch(playState, params)
            end,
        }),
        Button.new({
            x = centerX,
            y = 532,
            width = 250,
            height = 52,
            label = "MAIN MENU",
            onClick = function()
                playClick(self.app)
                local playState = self.app.states.play
                local sim = playState and playState.sim
                if sim and sim:isZenMode() and sim.score > 0 and self.app.saveManager then
                    self.app.saveManager:recordRunResult(sim:getRunSummary())
                    self.app.saveManager:save()
                end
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

    love.graphics.setColor(0.02, 0.03, 0.06, 0.78)
    love.graphics.rectangle("fill", 0, 0, w, h)

    -- Frosted cam panel
    local px, py, pw, ph = 95, 270, w - 190, 354
    love.graphics.setColor(Config.COLORS.BOARD_TILE_A[1], Config.COLORS.BOARD_TILE_A[2], Config.COLORS.BOARD_TILE_A[3], 0.94)
    love.graphics.rectangle("fill", px, py, pw, ph, 18, 18)
    love.graphics.setColor(Config.COLORS.BOARD_BORDER[1], Config.COLORS.BOARD_BORDER[2], Config.COLORS.BOARD_BORDER[3], 0.75)
    love.graphics.setLineWidth(1.8)
    love.graphics.rectangle("line", px, py, pw, ph, 18, 18)

    if fonts then fonts:set("title") end
    love.graphics.setColor(Config.COLORS.TEXT_PRIMARY)
    love.graphics.printf("PAUSED", 0, 304, w, "center")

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
