-- Modern Ana Menü Ekranı (MenuState)
-- Canlı animasyonlu arka plan yılanı, 5 Oyun Modu (Arcade, Classic, Time Attack, Zen, Campaign),
-- Harita seçimi, Skinler, Başarımlar/Görevler, İstatistikler/Top 5 ve Ayarlar erişimi.

local Config = require("src.config")
local Button = require("src.ui.button")
local Levels = require("src.game.levels")
local SnakeRenderer = require("src.render.snake_renderer")

local MenuState = {}
MenuState.__index = MenuState

local function playClick(app)
    if app and app.audioManager then
        app.audioManager:playSfx("click")
    end
end

function MenuState.new(app)
    local self = setmetatable({
        app = app,
        isOpaque = true,
        buttons = {},
        elapsedTime = 0,
    }, MenuState)

    self.playBtn = Button.new({
        x = 90,
        y = 330,
        width = 360,
        height = 62,
        label = "PLAY",
        bgColor = Config.COLORS.SNAKE_BODY,
        accentColor = Config.COLORS.SNAKE_HEAD,
        active = true,
        onClick = function()
            playClick(self.app)
            self.app.stateManager:switch(self.app.states.play)
        end,
    })

    self.modeBtn = Button.new({
        x = 30,
        y = 412,
        width = 230,
        height = 52,
        label = "MODE: ARCADE",
        accentColor = Config.COLORS.SNAKE_HEAD,
        onClick = function()
            playClick(self.app)
            local s = self.app.saveManager:getSettings()
            s.selectedMode = (s.selectedMode == "arcade") and "classic" or "arcade"
            self.app.saveManager:save()
            self:refreshLabels()
        end,
    })

    self.mapBtn = Button.new({
        x = 280,
        y = 412,
        width = 230,
        height = 52,
        label = "MAP: OPEN",
        accentColor = Config.COLORS.POWERUP_GHOST,
        onClick = function()
            local s = self.app.saveManager:getSettings()
            if s.selectedMode == "classic" or s.selectedMode == "campaign" then
                return
            end
            playClick(self.app)
            s.selectedMap = Levels.getNextMapId(s.selectedMap or "open")
            self.app.saveManager:save()
            self:refreshLabels()
        end,
    })

    -- Özel Oyun Modları (1 dokunuşla seçim)
    self.timeAttackBtn = Button.new({
        x = 30,
        y = 484,
        width = 152,
        height = 56,
        label = "TIME",
        subtitle = "60s Attack",
        accentColor = Config.COLORS.ACCENT_TIME,
        onClick = function()
            playClick(self.app)
            local s = self.app.saveManager:getSettings()
            s.selectedMode = "time_attack"
            self.app.saveManager:save()
            self:refreshLabels()
        end,
    })

    self.zenBtn = Button.new({
        x = 194,
        y = 484,
        width = 152,
        height = 56,
        label = "ZEN",
        subtitle = "No Death",
        accentColor = Config.COLORS.ACCENT_ZEN,
        onClick = function()
            playClick(self.app)
            local s = self.app.saveManager:getSettings()
            s.selectedMode = "zen"
            self.app.saveManager:save()
            self:refreshLabels()
        end,
    })

    self.campaignBtn = Button.new({
        x = 358,
        y = 484,
        width = 152,
        height = 56,
        label = "CAMPAIGN",
        subtitle = "LVL 1/5",
        accentColor = Config.COLORS.ACCENT_CAMP,
        onClick = function()
            playClick(self.app)
            local s = self.app.saveManager:getSettings()
            s.selectedMode = "campaign"
            self.app.saveManager:save()
            self:refreshLabels()
        end,
    })

    -- Tekrar Oynanabilirlik Hub Butonları
    self.skinsBtn = Button.new({
        x = 30,
        y = 560,
        width = 152,
        height = 54,
        label = "SKINS",
        accentColor = Config.COLORS.POWERUP_SHRINK,
        onClick = function()
            playClick(self.app)
            if self.app.states.skins then
                self.app.stateManager:push(self.app.states.skins)
            end
        end,
    })

    self.questsBtn = Button.new({
        x = 194,
        y = 560,
        width = 152,
        height = 54,
        label = "QUESTS",
        accentColor = Config.COLORS.FOOD_GOLDEN,
        onClick = function()
            playClick(self.app)
            if self.app.states.quests then
                self.app.stateManager:push(self.app.states.quests)
            end
        end,
    })

    self.statsBtn = Button.new({
        x = 358,
        y = 560,
        width = 152,
        height = 54,
        label = "STATS",
        accentColor = Config.COLORS.PORTAL_A,
        onClick = function()
            playClick(self.app)
            if self.app.states.stats then
                self.app.stateManager:push(self.app.states.stats)
            end
        end,
    })

    self.settingsBtn = Button.new({
        x = 90,
        y = 636,
        width = 360,
        height = 52,
        label = "SETTINGS",
        onClick = function()
            playClick(self.app)
            self.app.stateManager:push(self.app.states.settings)
        end,
    })

    self.buttons = {
        self.playBtn,
        self.modeBtn,
        self.mapBtn,
        self.timeAttackBtn,
        self.zenBtn,
        self.campaignBtn,
        self.skinsBtn,
        self.questsBtn,
        self.statsBtn,
        self.settingsBtn,
    }
    return self
end

function MenuState:refreshLabels()
    local s = self.app.saveManager:getSettings()
    local mode = s.selectedMode or Config.DEFAULT_MODE
    local modeLabel = (Config.MODES[mode] and Config.MODES[mode].label) or string.upper(mode)
    local map = (mode == "classic") and "open" or (s.selectedMap or "open")

    self.modeBtn.label = "MODE: " .. modeLabel
    if mode == "classic" then
        self.mapBtn.label = "MAP: OPEN (CLASSIC)"
        self.mapBtn.disabled = true
    elseif mode == "campaign" then
        local lvlNum = self.app.saveManager.getCampaignUnlockedLevel and self.app.saveManager:getCampaignUnlockedLevel() or 1
        local lvl = Levels.getCampaignLevel(lvlNum)
        self.mapBtn.label = "STAGE: " .. string.upper(lvl.map)
        self.mapBtn.disabled = true
    else
        self.mapBtn.label = "MAP: " .. string.upper(map)
        self.mapBtn.disabled = false
    end

    local campLvl = self.app.saveManager.getCampaignUnlockedLevel and self.app.saveManager:getCampaignUnlockedLevel() or 1
    self.campaignBtn.subtitle = string.format("LVL %d/%d", campLvl, Levels.getCampaignCount())

    self.modeBtn.active = (mode == "arcade" or mode == "classic")
    self.timeAttackBtn.active = (mode == "time_attack")
    self.zenBtn.active = (mode == "zen")
    self.campaignBtn.active = (mode == "campaign")
end

function MenuState:enter()
    self:refreshLabels()
    self.app.input:resetTouch()
    self.app.input:setCallbacks(nil, function(action)
        if action == "confirm" then
            playClick(self.app)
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

function MenuState:update(dt)
    local safeDt = (type(dt) == "number" and dt == dt and dt > 0) and math.min(dt, 0.25) or 0
    self.elapsedTime = self.elapsedTime + safeDt
end

function MenuState:draw()
    local w = Config.SCREEN.VIRTUAL_WIDTH
    local h = Config.SCREEN.VIRTUAL_HEIGHT
    local settings = self.app.saveManager:getSettings()
    local mode = settings.selectedMode or Config.DEFAULT_MODE
    local modeLabel = (Config.MODES[mode] and Config.MODES[mode].label) or string.upper(mode)
    local best = self.app.saveManager:getHighScore(mode)
    local coins = self.app.saveManager.getCoins and self.app.saveManager:getCoins() or 0
    local fonts = self.app.fonts
    local t = self.elapsedTime

    -- Derin modern koyu zemin
    love.graphics.setColor(Config.COLORS.BACKGROUND)
    love.graphics.rectangle("fill", 0, 0, w, h)

    -- Ambiyans siber parıltı küreleri
    local ox1 = w * 0.25 + math.sin(t * 0.7) * 40
    local oy1 = 180 + math.cos(t * 0.5) * 25
    love.graphics.setColor(Config.COLORS.PORTAL_A[1], Config.COLORS.PORTAL_A[2], Config.COLORS.PORTAL_A[3], 0.08)
    love.graphics.circle("fill", ox1, oy1, 150)

    local ox2 = w * 0.78 + math.cos(t * 0.6) * 35
    local oy2 = 760 + math.sin(t * 0.8) * 30
    love.graphics.setColor(Config.COLORS.PORTAL_B[1], Config.COLORS.PORTAL_B[2], Config.COLORS.PORTAL_B[3], 0.07)
    love.graphics.circle("fill", ox2, oy2, 165)

    -- İnce dekoratif arka plan ızgara çizgileri
    love.graphics.setColor(1, 1, 1, 0.025)
    love.graphics.setLineWidth(1)
    for gx = 0, w, 45 do
        love.graphics.line(gx, 0, gx, h)
    end
    for gy = 0, h, 45 do
        love.graphics.line(0, gy, w, gy)
    end

    -- Başlık ve neon parıltı gölgesi
    if fonts then fonts:set("title") end
    love.graphics.setColor(Config.COLORS.SNAKE_HEAD[1], Config.COLORS.SNAKE_HEAD[2], Config.COLORS.SNAKE_HEAD[3], 0.25)
    love.graphics.printf("ADVANCED SNAKE", 2, 82, w, "center")
    love.graphics.setColor(Config.COLORS.SNAKE_HEAD)
    love.graphics.printf("ADVANCED SNAKE", 0, 80, w, "center")

    if fonts then fonts:set("small") end
    love.graphics.setColor(Config.COLORS.TEXT_MUTED)
    love.graphics.printf("BOOST EDITION  •  v" .. Config.VERSION, 0, 134, w, "center")

    -- Seçili skin ile canlı dalgalanan dekoratif yılan
    SnakeRenderer.drawDecorativeSnake(
        w * 0.5,
        202,
        10,
        20,
        11,
        settings.selectedSkin or "classic",
        t,
        7.5
    )

    -- En İyi Skor + Altın Bakiyesi Cam Rozet
    love.graphics.setColor(Config.COLORS.BOARD_TILE_B[1], Config.COLORS.BOARD_TILE_B[2], Config.COLORS.BOARD_TILE_B[3], 0.85)
    love.graphics.rectangle("fill", 50, 250, w - 100, 56, 12, 12)
    love.graphics.setColor(Config.COLORS.BOARD_BORDER[1], Config.COLORS.BOARD_BORDER[2], Config.COLORS.BOARD_BORDER[3], 0.65)
    love.graphics.setLineWidth(1.5)
    love.graphics.rectangle("line", 50, 250, w - 100, 56, 12, 12)

    if fonts then fonts:set("body") end
    love.graphics.setColor(Config.COLORS.FOOD_GOLDEN)
    love.graphics.printf(string.format("BEST (%s): %d", modeLabel, best), 60, 258, w - 120, "center")
    if fonts then fonts:set("small") end
    love.graphics.setColor(Config.COLORS.TEXT_PRIMARY)
    love.graphics.printf(string.format("COINS: %d   |   SKIN: %s", coins, string.upper(settings.selectedSkin or "classic")), 60, 282, w - 120, "center")

    -- Butonlar
    local btnFont = fonts and fonts:get("button") or nil
    local subFont = fonts and fonts:get("small") or nil
    for _, btn in ipairs(self.buttons) do
        btn:draw(btnFont, subFont)
    end

    if fonts then fonts:set("small") end
    love.graphics.setColor(Config.COLORS.TEXT_MUTED)
    love.graphics.printf("ENTER / SPACE: Play  |  ESC: Quit", 0, 885, w, "center")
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
