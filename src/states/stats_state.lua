-- İstatistikler ve Harita/Mod Bazlı Top 5 Skor Tablosu (StatsState)

local Config = require("src.config")
local Button = require("src.ui.button")
local Levels = require("src.game.levels")

local StatsState = {}
StatsState.__index = StatsState

local MODE_CYCLE = { "arcade", "classic", "time_attack", "zen", "campaign" }

local function nextInList(list, current)
    for i = 1, #list do
        if list[i] == current then
            return list[(i % #list) + 1]
        end
    end
    return list[1]
end

local function playClick(app)
    if app and app.audioManager then
        app.audioManager:playSfx("click")
    end
end

function StatsState.new(app)
    local self = setmetatable({
        app = app,
        isOpaque = true,
        filterMode = "arcade",
        filterMap = "open",
        buttons = {},
    }, StatsState)

    self.modeBtn = Button.new({
        x = 30,
        y = 430,
        width = 230,
        height = 48,
        label = "MODE: ARCADE",
        accentColor = Config.COLORS.POWERUP_GHOST,
        onClick = function()
            playClick(self.app)
            self.filterMode = nextInList(MODE_CYCLE, self.filterMode)
            if self.filterMode == "classic" then
                self.filterMap = "open"
            end
            self:refreshLabels()
        end,
    })

    self.mapBtn = Button.new({
        x = 280,
        y = 430,
        width = 230,
        height = 48,
        label = "MAP: OPEN",
        accentColor = Config.COLORS.SNAKE_HEAD,
        onClick = function()
            if self.filterMode == "classic" then
                return
            end
            playClick(self.app)
            self.filterMap = Levels.getNextMapId(self.filterMap)
            self:refreshLabels()
        end,
    })

    self.backBtn = Button.new({
        x = (Config.SCREEN.VIRTUAL_WIDTH - 260) / 2,
        y = 850,
        width = 260,
        height = 54,
        label = "BACK",
        onClick = function()
            playClick(self.app)
            self.app.stateManager:pop()
        end,
    })

    self.buttons = { self.modeBtn, self.mapBtn, self.backBtn }
    return self
end

function StatsState:refreshLabels()
    local modeLabel = (Config.MODES[self.filterMode] and Config.MODES[self.filterMode].label) or string.upper(self.filterMode)
    self.modeBtn.label = modeLabel
    self.mapBtn.label = "MAP: " .. string.upper(self.filterMap)
    self.mapBtn.disabled = (self.filterMode == "classic")
end

function StatsState:enter()
    local s = self.app.saveManager:getSettings()
    self.filterMode = s.selectedMode or "arcade"
    self.filterMap = (self.filterMode == "classic") and "open" or (s.selectedMap or "open")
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

function StatsState:exit()
    self.app.input:setCallbacks(nil, nil)
end

function StatsState:draw()
    if not (love and love.graphics) then
        return
    end
    local w = Config.SCREEN.VIRTUAL_WIDTH
    local h = Config.SCREEN.VIRTUAL_HEIGHT
    local fonts = self.app.fonts
    local sm = self.app.saveManager
    local stats = sm:getStats()

    love.graphics.setColor(Config.COLORS.BACKGROUND)
    love.graphics.rectangle("fill", 0, 0, w, h)

    if fonts then fonts:set("title") end
    love.graphics.setColor(Config.COLORS.TEXT_PRIMARY)
    love.graphics.printf("STATS & TOP 5", 0, 56, w, "center")

    -- Yaşam Boyu İstatistikler Kartı (2 sütun x 3 satır)
    local cardX, cardY, cardW, cardH = 30, 122, w - 60, 240
    love.graphics.setColor(Config.COLORS.BOARD_TILE_B)
    love.graphics.rectangle("fill", cardX, cardY, cardW, cardH, 14, 14)
    love.graphics.setColor(Config.COLORS.BOARD_BORDER[1], Config.COLORS.BOARD_BORDER[2], Config.COLORS.BOARD_BORDER[3], 0.7)
    love.graphics.setLineWidth(1.6)
    love.graphics.rectangle("line", cardX, cardY, cardW, cardH, 14, 14)

    local statCells = {
        { label = "GAMES PLAYED", value = tostring(stats.totalGames or 0), col = Config.COLORS.TEXT_PRIMARY },
        { label = "FOOD EATEN", value = tostring(stats.totalFoodEaten or 0), col = Config.COLORS.FOOD_STANDARD },
        { label = "LONGEST SNAKE", value = tostring(stats.longestSnake or 3), col = Config.COLORS.SNAKE_HEAD },
        { label = "BEST COMBO", value = "x" .. tostring(stats.highestCombo or 1), col = Config.COLORS.FOOD_GOLDEN },
        { label = "PORTALS USED", value = tostring(stats.totalPortalsUsed or 0), col = Config.COLORS.PORTAL_A },
        { label = "SHIELD SAVES", value = tostring(stats.totalShieldSaves or 0), col = Config.COLORS.POWERUP_SHIELD },
    }

    local cellW = cardW / 2
    local cellH = cardH / 3
    for idx, item in ipairs(statCells) do
        local c = (idx - 1) % 2
        local r = math.floor((idx - 1) / 2)
        local sx = cardX + c * cellW
        local sy = cardY + r * cellH
        if fonts then fonts:set("small") end
        love.graphics.setColor(Config.COLORS.TEXT_MUTED)
        love.graphics.printf(item.label, sx, sy + 14, cellW, "center")
        if fonts then fonts:set("heading") end
        love.graphics.setColor(item.col)
        love.graphics.printf(item.value, sx, sy + 36, cellW, "center")
    end

    -- Top 5 Başlık & Filtreler
    if fonts then fonts:set("heading") end
    love.graphics.setColor(Config.COLORS.FOOD_GOLDEN)
    love.graphics.printf("TOP 5 LEADERBOARD", 0, 384, w, "center")

    local btnFont = fonts and fonts:get("button") or nil
    self.modeBtn:draw(btnFont)
    self.mapBtn:draw(btnFont)

    -- Top 5 Listesi
    local entries = sm:getLeaderboard(self.filterMode, self.filterMap)
    local listY = 496
    local rowH = 58

    if #entries == 0 then
        love.graphics.setColor(Config.COLORS.BOARD_TILE_B)
        love.graphics.rectangle("fill", 30, listY, w - 60, 120, 12, 12)
        if fonts then fonts:set("body") end
        love.graphics.setColor(Config.COLORS.TEXT_MUTED)
        love.graphics.printf("NO SCORES RECORDED YET", 30, listY + 48, w - 60, "center")
    else
        for i = 1, 5 do
            local entry = entries[i]
            local ry = listY + (i - 1) * (rowH + 8)
            love.graphics.setColor(Config.COLORS.BOARD_TILE_B)
            love.graphics.rectangle("fill", 30, ry, w - 60, rowH, 10, 10)
            local rankCol = (i == 1) and Config.COLORS.FOOD_GOLDEN
                or ((i == 2) and Config.COLORS.TEXT_PRIMARY or Config.COLORS.TEXT_MUTED)
            love.graphics.setColor(rankCol[1], rankCol[2], rankCol[3], i == 1 and 0.85 or 0.35)
            love.graphics.setLineWidth(i == 1 and 2 or 1.2)
            love.graphics.rectangle("line", 30, ry, w - 60, rowH, 10, 10)

            if entry then
                if fonts then fonts:set("heading") end
                love.graphics.setColor(rankCol)
                love.graphics.print(string.format("#%d", i), 48, ry + 14)

                love.graphics.setColor(Config.COLORS.TEXT_PRIMARY)
                love.graphics.print(string.format("%d PTS", entry.score), 110, ry + 14)

                if fonts then fonts:set("small") end
                love.graphics.setColor(Config.COLORS.TEXT_MUTED)
                love.graphics.printf(
                    string.format("LEN %d  |  x%d", entry.length or 3, entry.combo or 1),
                    30,
                    ry + 20,
                    w - 78,
                    "right"
                )
            else
                if fonts then fonts:set("small") end
                love.graphics.setColor(Config.COLORS.TEXT_MUTED)
                love.graphics.print(string.format("#%d  ---", i), 48, ry + 20)
            end
        end
    end

    self.backBtn:draw(btnFont)
end

function StatsState:keypressed(key)
    self.app.input:keypressed(key)
end

function StatsState:mousemoved(vx, vy)
    for _, btn in ipairs(self.buttons) do
        btn:pointerMoved(vx, vy)
    end
end

function StatsState:mousepressed(vx, vy, button)
    if button ~= 1 then return end
    for _, btn in ipairs(self.buttons) do
        if btn:pointerPressed(vx, vy, "mouse") then break end
    end
end

function StatsState:mousereleased(vx, vy, button)
    if button ~= 1 then return end
    for _, btn in ipairs(self.buttons) do
        if btn:pointerReleased(vx, vy, "mouse") then break end
    end
end

function StatsState:touchpressed(id, vx, vy)
    for _, btn in ipairs(self.buttons) do
        if btn:pointerPressed(vx, vy, id) then break end
    end
end

function StatsState:touchreleased(id, vx, vy)
    for _, btn in ipairs(self.buttons) do
        if btn:pointerReleased(vx, vy, id) then break end
    end
end

return StatsState
