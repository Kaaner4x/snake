-- Yılan Skinleri & Renk Temaları Mağazası (SkinsState)
-- Kazanılan altınlarla 6 görünümü (Classic, Neon, Ice, Fire, Rainbow, Retro) açma ve kuşanma.

local Config = require("src.config")
local Button = require("src.ui.button")
local Progression = require("src.game.progression")
local SnakeRenderer = require("src.render.snake_renderer")

local SkinsState = {}
SkinsState.__index = SkinsState

local function playSfx(app, name)
    if app and app.audioManager then
        app.audioManager:playSfx(name or "click")
    end
end

function SkinsState.new(app)
    local self = setmetatable({
        app = app,
        isOpaque = true,
        buttons = {},
        skinButtons = {},
        elapsedTime = 0,
        statusMsg = nil,
        statusTimer = 0,
    }, SkinsState)

    local skins = Progression.getAllSkins()
    local cardW = 230
    local cardH = 148
    local gapX = 20
    local gapY = 18
    local startX = (Config.SCREEN.VIRTUAL_WIDTH - (cardW * 2 + gapX)) / 2 -- 30
    local startY = 195

    for idx, skin in ipairs(skins) do
        local col = (idx - 1) % 2
        local row = math.floor((idx - 1) / 2)
        local x = startX + col * (cardW + gapX)
        local y = startY + row * (cardH + gapY)

        local btn = Button.new({
            x = x,
            y = y,
            width = cardW,
            height = cardH,
            label = skin.name,
            accentColor = skin.accent or skin.head,
            bgColor = Config.COLORS.BOARD_TILE_B,
            onClick = function()
                self:_onSkinClick(skin)
            end,
        })
        btn.skin = skin
        self.skinButtons[#self.skinButtons + 1] = btn
        self.buttons[#self.buttons + 1] = btn
    end

    self.backBtn = Button.new({
        x = (Config.SCREEN.VIRTUAL_WIDTH - 260) / 2,
        y = 820,
        width = 260,
        height = 54,
        label = "BACK",
        bgColor = Config.COLORS.BOARD_TILE_B,
        onClick = function()
            playSfx(self.app, "click")
            self.app.stateManager:pop()
        end,
    })
    self.buttons[#self.buttons + 1] = self.backBtn

    return self
end

function SkinsState:_onSkinClick(skin)
    local sm = self.app.saveManager
    local settings = sm:getSettings()

    if sm:isSkinUnlocked(skin.id) then
        settings.selectedSkin = skin.id
        sm:save()
        playSfx(self.app, "click")
        self.statusMsg = skin.name .. " EQUIPPED!"
        self.statusTimer = 1.6
    else
        local ok, err = sm:unlockSkin(skin.id)
        if ok then
            settings.selectedSkin = skin.id
            sm:save()
            playSfx(self.app, "golden")
            self.statusMsg = skin.name .. " UNLOCKED!"
            self.statusTimer = 2.0
        elseif err == "insufficient_coins" then
            playSfx(self.app, "shrink")
            self.statusMsg = string.format("NEED %d COINS", skin.cost)
            self.statusTimer = 1.6
        end
    end
    self:refreshState()
end

function SkinsState:refreshState()
    local sm = self.app.saveManager
    local selected = sm:getSettings().selectedSkin or "classic"
    for _, btn in ipairs(self.skinButtons) do
        btn.active = (btn.skin.id == selected)
    end
end

function SkinsState:enter()
    self.elapsedTime = 0
    self.statusMsg = nil
    self.statusTimer = 0
    self:refreshState()
    self.app.input:resetTouch()
    self.app.input:setCallbacks(nil, function(action)
        if action == "back" then
            playSfx(self.app, "click")
            self.app.stateManager:pop()
        end
    end)
    for _, btn in ipairs(self.buttons) do
        btn:reset()
    end
end

function SkinsState:exit()
    self.app.input:setCallbacks(nil, nil)
end

function SkinsState:update(dt)
    local safeDt = (type(dt) == "number" and dt == dt and dt > 0) and math.min(dt, 0.25) or 0
    self.elapsedTime = self.elapsedTime + safeDt
    if self.statusTimer > 0 then
        self.statusTimer = math.max(0, self.statusTimer - safeDt)
        if self.statusTimer == 0 then
            self.statusMsg = nil
        end
    end
end

function SkinsState:draw()
    if not (love and love.graphics) then
        return
    end
    local w = Config.SCREEN.VIRTUAL_WIDTH
    local h = Config.SCREEN.VIRTUAL_HEIGHT
    local fonts = self.app.fonts
    local sm = self.app.saveManager
    local coins = sm:getCoins()
    local selected = sm:getSettings().selectedSkin or "classic"

    love.graphics.setColor(Config.COLORS.BACKGROUND)
    love.graphics.rectangle("fill", 0, 0, w, h)

    if fonts then fonts:set("title") end
    love.graphics.setColor(Config.COLORS.TEXT_PRIMARY)
    love.graphics.printf("SNAKE SKINS", 0, 62, w, "center")

    if fonts then fonts:set("heading") end
    love.graphics.setColor(Config.COLORS.FOOD_GOLDEN)
    love.graphics.printf(string.format("COINS: %d", coins), 0, 118, w, "center")

    if self.statusMsg then
        if fonts then fonts:set("small") end
        love.graphics.setColor(Config.COLORS.SNAKE_HEAD)
        love.graphics.printf(self.statusMsg, 0, 156, w, "center")
    end

    -- 6 Skin kartı + canlı animasyonlu yılan önizlemesi
    for _, btn in ipairs(self.skinButtons) do
        local skin = btn.skin
        local unlocked = sm:isSkinUnlocked(skin.id)
        local isEquipped = (selected == skin.id)

        -- Kart arkaplanını çiz (etiketi özel olarak kendimiz çizeceğiz)
        btn.drawIcon = function(b)
            local yOff = b.pressed and 2 or 0
            local bx, by, bw, bh = b.x, b.y + yOff, b.width, b.height

            -- Canlı dalgalanan mini yılan önizlemesi
            SnakeRenderer.drawDecorativeSnake(
                bx + bw * 0.5,
                by + 48,
                6,
                19,
                10,
                skin.id,
                self.elapsedTime,
                4.5
            )

            -- Skin adı
            if fonts then fonts:set("body") end
            love.graphics.setColor(Config.COLORS.TEXT_PRIMARY)
            love.graphics.printf(skin.name, bx + 8, by + 84, bw - 16, "center")

            -- Durum / Fiyat rozeti
            if fonts then fonts:set("small") end
            if isEquipped then
                love.graphics.setColor(Config.COLORS.SNAKE_HEAD)
                love.graphics.printf("EQUIPPED", bx + 8, by + 114, bw - 16, "center")
            elseif unlocked then
                love.graphics.setColor(Config.COLORS.TEXT_MUTED)
                love.graphics.printf("TAP TO EQUIP", bx + 8, by + 114, bw - 16, "center")
            else
                local canAfford = coins >= skin.cost
                love.graphics.setColor(canAfford and Config.COLORS.FOOD_GOLDEN or Config.COLORS.FOOD_STANDARD)
                love.graphics.printf(string.format("UNLOCK: %d COINS", skin.cost), bx + 8, by + 114, bw - 16, "center")
            end
        end

        btn:draw(fonts and fonts:get("button") or nil)
    end

    self.backBtn:draw(fonts and fonts:get("button") or nil)
end

function SkinsState:keypressed(key)
    self.app.input:keypressed(key)
end

function SkinsState:mousemoved(vx, vy)
    for _, btn in ipairs(self.buttons) do
        btn:pointerMoved(vx, vy)
    end
end

function SkinsState:mousepressed(vx, vy, button)
    if button ~= 1 then return end
    for _, btn in ipairs(self.buttons) do
        if btn:pointerPressed(vx, vy, "mouse") then break end
    end
end

function SkinsState:mousereleased(vx, vy, button)
    if button ~= 1 then return end
    for _, btn in ipairs(self.buttons) do
        if btn:pointerReleased(vx, vy, "mouse") then break end
    end
end

function SkinsState:touchpressed(id, vx, vy)
    for _, btn in ipairs(self.buttons) do
        if btn:pointerPressed(vx, vy, id) then break end
    end
end

function SkinsState:touchreleased(id, vx, vy)
    for _, btn in ipairs(self.buttons) do
        if btn:pointerReleased(vx, vy, id) then break end
    end
end

return SkinsState
