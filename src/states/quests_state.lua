-- Başarımlar ve Günlük Görevler Ekranı (QuestsState)

local Config = require("src.config")
local Button = require("src.ui.button")
local Progression = require("src.game.progression")

local QuestsState = {}
QuestsState.__index = QuestsState

local function playClick(app)
    if app and app.audioManager then
        app.audioManager:playSfx("click")
    end
end

function QuestsState.new(app)
    local self = setmetatable({
        app = app,
        isOpaque = true,
        activeTab = "daily", -- "daily" veya "achievements"
        buttons = {},
    }, QuestsState)

    self.dailyTabBtn = Button.new({
        x = 30,
        y = 128,
        width = 230,
        height = 48,
        label = "DAILY QUESTS",
        accentColor = Config.COLORS.FOOD_GOLDEN,
        onClick = function()
            playClick(self.app)
            self.activeTab = "daily"
            self:refreshTabs()
        end,
    })

    self.achTabBtn = Button.new({
        x = 280,
        y = 128,
        width = 230,
        height = 48,
        label = "ACHIEVEMENTS",
        accentColor = Config.COLORS.SNAKE_HEAD,
        onClick = function()
            playClick(self.app)
            self.activeTab = "achievements"
            self:refreshTabs()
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

    self.buttons = { self.dailyTabBtn, self.achTabBtn, self.backBtn }
    return self
end

function QuestsState:refreshTabs()
    self.dailyTabBtn.active = (self.activeTab == "daily")
    self.achTabBtn.active = (self.activeTab == "achievements")
end

function QuestsState:enter()
    Progression.ensureDailyQuests(self.app.saveManager.data)
    self:refreshTabs()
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

function QuestsState:exit()
    self.app.input:setCallbacks(nil, nil)
end

function QuestsState:draw()
    if not (love and love.graphics) then
        return
    end
    local w = Config.SCREEN.VIRTUAL_WIDTH
    local h = Config.SCREEN.VIRTUAL_HEIGHT
    local fonts = self.app.fonts
    local sm = self.app.saveManager

    love.graphics.setColor(Config.COLORS.BACKGROUND)
    love.graphics.rectangle("fill", 0, 0, w, h)

    if fonts then fonts:set("title") end
    love.graphics.setColor(Config.COLORS.TEXT_PRIMARY)
    love.graphics.printf("QUESTS & BADGES", 0, 56, w, "center")

    local btnFont = fonts and fonts:get("button") or nil
    self.dailyTabBtn:draw(btnFont)
    self.achTabBtn:draw(btnFont)

    if self.activeTab == "daily" then
        local daily = Progression.ensureDailyQuests(sm.data)
        if fonts then fonts:set("small") end
        love.graphics.setColor(Config.COLORS.TEXT_MUTED)
        love.graphics.printf("DAILY RESET: " .. tostring(daily.date), 0, 190, w, "center")

        local cardY = 224
        for _, q in ipairs(daily.quests) do
            local cardX, cardW, cardH = 30, w - 60, 118
            local col = q.completed and Config.COLORS.SNAKE_HEAD or Config.COLORS.FOOD_GOLDEN

            love.graphics.setColor(Config.COLORS.BOARD_TILE_B)
            love.graphics.rectangle("fill", cardX, cardY, cardW, cardH, 12, 12)
            love.graphics.setColor(col[1], col[2], col[3], q.completed and 0.9 or 0.5)
            love.graphics.setLineWidth(1.8)
            love.graphics.rectangle("line", cardX, cardY, cardW, cardH, 12, 12)

            if fonts then fonts:set("body") end
            love.graphics.setColor(Config.COLORS.TEXT_PRIMARY)
            love.graphics.print(q.title, cardX + 16, cardY + 14)

            if fonts then fonts:set("small") end
            love.graphics.setColor(col)
            local rewardTxt = q.completed and "COMPLETED!" or string.format("+%d COINS", q.reward or 0)
            love.graphics.printf(rewardTxt, cardX, cardY + 16, cardW - 16, "right")

            -- İlerleme çubuğu
            local ratio = math.max(0, math.min(1, (q.progress or 0) / math.max(1, q.target or 1)))
            local bx, by, bw, bh = cardX + 16, cardY + 58, cardW - 32, 16
            love.graphics.setColor(Config.COLORS.BOARD_TILE_A)
            love.graphics.rectangle("fill", bx, by, bw, bh, 6, 6)
            love.graphics.setColor(col)
            love.graphics.rectangle("fill", bx, by, bw * ratio, bh, 6, 6)

            love.graphics.setColor(Config.COLORS.TEXT_MUTED)
            love.graphics.print(string.format("%d / %d", q.progress or 0, q.target or 1), bx, by + 24)

            cardY = cardY + cardH + 16
        end
    else
        local unlockedMap = sm.data.achievements or {}
        local unlockedCount = 0
        for _, ach in ipairs(Progression.ACHIEVEMENTS) do
            if unlockedMap[ach.id] then
                unlockedCount = unlockedCount + 1
            end
        end

        if fonts then fonts:set("small") end
        love.graphics.setColor(Config.COLORS.TEXT_MUTED)
        love.graphics.printf(
            string.format("UNLOCKED: %d / %d", unlockedCount, #Progression.ACHIEVEMENTS),
            0,
            188,
            w,
            "center"
        )

        local y = 216
        local rowH = 70
        for _, ach in ipairs(Progression.ACHIEVEMENTS) do
            local isDone = unlockedMap[ach.id] == true
            local col = isDone and Config.COLORS.SNAKE_HEAD or Config.COLORS.BOARD_BORDER

            love.graphics.setColor(Config.COLORS.BOARD_TILE_B)
            love.graphics.rectangle("fill", 30, y, w - 60, rowH, 10, 10)
            love.graphics.setColor(col[1], col[2], col[3], isDone and 0.9 or 0.4)
            love.graphics.setLineWidth(1.5)
            love.graphics.rectangle("line", 30, y, w - 60, rowH, 10, 10)

            if fonts then fonts:set("body") end
            love.graphics.setColor(isDone and Config.COLORS.TEXT_PRIMARY or Config.COLORS.TEXT_MUTED)
            love.graphics.print(ach.title, 46, y + 10)

            if fonts then fonts:set("small") end
            love.graphics.setColor(Config.COLORS.TEXT_MUTED)
            love.graphics.print(ach.desc, 46, y + 38)

            love.graphics.setColor(isDone and Config.COLORS.SNAKE_HEAD or Config.COLORS.FOOD_GOLDEN)
            love.graphics.printf(
                isDone and "UNLOCKED" or string.format("+%dc", ach.reward),
                30,
                y + 22,
                w - 76,
                "right"
            )

            y = y + rowH + 8
        end
    end

    self.backBtn:draw(btnFont)
end

function QuestsState:keypressed(key)
    self.app.input:keypressed(key)
end

function QuestsState:mousemoved(vx, vy)
    for _, btn in ipairs(self.buttons) do
        btn:pointerMoved(vx, vy)
    end
end

function QuestsState:mousepressed(vx, vy, button)
    if button ~= 1 then return end
    for _, btn in ipairs(self.buttons) do
        if btn:pointerPressed(vx, vy, "mouse") then break end
    end
end

function QuestsState:mousereleased(vx, vy, button)
    if button ~= 1 then return end
    for _, btn in ipairs(self.buttons) do
        if btn:pointerReleased(vx, vy, "mouse") then break end
    end
end

function QuestsState:touchpressed(id, vx, vy)
    for _, btn in ipairs(self.buttons) do
        if btn:pointerPressed(vx, vy, id) then break end
    end
end

function QuestsState:touchreleased(id, vx, vy)
    for _, btn in ipairs(self.buttons) do
        if btn:pointerReleased(vx, vy, id) then break end
    end
end

return QuestsState
