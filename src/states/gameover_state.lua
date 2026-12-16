-- Modern Oyun Sonu Ekranı (GameOverState)
-- Skor, En İyi Skor, Kazanılan Altın, Başarım/Görev bildirimleri ve Bölüm Modu "NEXT STAGE" desteği.

local Config = require("src.config")
local Button = require("src.ui.button")
local Levels = require("src.game.levels")

local GameOverState = {}
GameOverState.__index = GameOverState

local REASON_LABELS = {
    wall = "WALL COLLISION",
    obstacle = "OBSTACLE HIT",
    self = "SELF COLLISION",
    won = "BOARD CLEARED!",
    time_up = "TIME'S UP!",
    level_clear = "STAGE CLEARED!",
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

    local centerX = (Config.SCREEN.VIRTUAL_WIDTH - 260) / 2
    self.primaryBtn = Button.new({
        x = centerX,
        y = 590,
        width = 260,
        height = 56,
        label = "PLAY AGAIN",
        bgColor = Config.COLORS.SNAKE_BODY,
        accentColor = Config.COLORS.SNAKE_HEAD,
        active = true,
        onClick = function()
            playClick(self.app)
            self:_launchNextPlay()
        end,
    })

    self.menuBtn = Button.new({
        x = centerX,
        y = 664,
        width = 260,
        height = 52,
        label = "MAIN MENU",
        onClick = function()
            playClick(self.app)
            self.app.stateManager:switch(self.app.states.menu)
        end,
    })

    self.buttons = { self.primaryBtn, self.menuBtn }
    return self
end

function GameOverState:_hasNextCampaignStage()
    return self.result
        and self.result.mode == "campaign"
        and self.result.endReason == "level_clear"
        and (self.result.campaignLevel or 1) < Levels.getCampaignCount()
end

function GameOverState:_launchNextPlay()
    local params = nil
    if self.result and (self.result.mode or self.result.map) then
        local nextLevel = self.result.campaignLevel
        if self:_hasNextCampaignStage() then
            nextLevel = (self.result.campaignLevel or 1) + 1
        end
        params = {
            mode = self.result.mode,
            map = self.result.map,
            campaignLevel = nextLevel,
        }
    end
    self.app.stateManager:switch(self.app.states.play, params)
end

function GameOverState:enter(params)
    self.result = params or {}
    self.primaryBtn.label = self:_hasNextCampaignStage() and "NEXT STAGE" or "PLAY AGAIN"

    self.app.input:resetTouch()
    self.app.input:setCallbacks(nil, function(action)
        if action == "confirm" then
            playClick(self.app)
            self:_launchNextPlay()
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
    local r = self.result

    love.graphics.setColor(Config.COLORS.BACKGROUND)
    love.graphics.rectangle("fill", 0, 0, w, h)

    local isWin = r.isWon == true
    local title = isWin and (r.endReason == "level_clear" and "STAGE CLEAR!" or "YOU WIN!") or "GAME OVER"
    local titleCol = isWin and Config.COLORS.FOOD_GOLDEN or Config.COLORS.FOOD_STANDARD

    if fonts then fonts:set("title") end
    love.graphics.setColor(titleCol[1], titleCol[2], titleCol[3], 0.25)
    love.graphics.printf(title, 2, 118, w, "center")
    love.graphics.setColor(titleCol)
    love.graphics.printf(title, 0, 116, w, "center")

    local reasonText = REASON_LABELS[r.endReason]
    if reasonText then
        if fonts then fonts:set("body") end
        love.graphics.setColor(Config.COLORS.TEXT_MUTED)
        love.graphics.printf(reasonText, 0, 168, w, "center")
    end

    -- Glassmorphic özet kartı
    local cardX, cardY, cardW, cardH = 40, 214, w - 80, 342
    love.graphics.setColor(Config.COLORS.BOARD_TILE_B)
    love.graphics.rectangle("fill", cardX, cardY, cardW, cardH, 16, 16)
    love.graphics.setColor(titleCol[1], titleCol[2], titleCol[3], 0.55)
    love.graphics.setLineWidth(1.8)
    love.graphics.rectangle("line", cardX, cardY, cardW, cardH, 16, 16)

    if fonts then fonts:set("heading") end
    love.graphics.setColor(Config.COLORS.TEXT_PRIMARY)
    love.graphics.printf(string.format("SCORE: %d", r.score or 0), cardX, cardY + 22, cardW, "center")
    love.graphics.printf(string.format("BEST: %d", r.highScore or 0), cardX, cardY + 58, cardW, "center")

    if r.isNewRecord then
        love.graphics.setColor(Config.COLORS.FOOD_GOLDEN)
        love.graphics.printf("NEW HIGH SCORE!", cardX, cardY + 96, cardW, "center")
    end

    if fonts then fonts:set("small") end
    love.graphics.setColor(Config.COLORS.TEXT_MUTED)
    local modeLabel = (Config.MODES[r.mode] and Config.MODES[r.mode].label) or string.upper(r.mode or Config.DEFAULT_MODE)
    love.graphics.printf(
        string.format("%s  |  %s", modeLabel, string.upper(r.map or "open")),
        cardX,
        cardY + 134,
        cardW,
        "center"
    )

    -- Altın + Kombo + Uzunluk özeti
    love.graphics.setColor(Config.COLORS.FOOD_GOLDEN)
    if fonts then fonts:set("body") end
    love.graphics.printf(string.format("+%d COINS EARNED", r.coinsEarned or 0), cardX, cardY + 168, cardW, "center")

    if fonts then fonts:set("small") end
    love.graphics.setColor(Config.COLORS.TEXT_PRIMARY)
    love.graphics.printf(
        string.format("MAX COMBO: x%d   |   MAX LENGTH: %d", r.maxCombo or 1, r.maxLength or 3),
        cardX,
        cardY + 202,
        cardW,
        "center"
    )

    -- Yeni açılan başarımlar / tamamlanan görevler
    local highlights = {}
    if type(r.newAchievements) == "table" then
        for _, a in ipairs(r.newAchievements) do
            highlights[#highlights + 1] = "BADGE: " .. a.title .. " (+" .. tostring(a.reward) .. "c)"
        end
    end
    if type(r.completedQuests) == "table" then
        for _, q in ipairs(r.completedQuests) do
            highlights[#highlights + 1] = "QUEST: " .. q.title .. " (+" .. tostring(q.reward) .. "c)"
        end
    end

    if #highlights > 0 then
        local hy = cardY + 236
        love.graphics.setColor(Config.COLORS.SNAKE_HEAD)
        for i = 1, math.min(3, #highlights) do
            love.graphics.printf(highlights[i], cardX + 12, hy + (i - 1) * 24, cardW - 24, "center")
        end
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
