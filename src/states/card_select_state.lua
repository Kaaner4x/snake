-- Roguelite Seviye Atlama Kart Seçim Ekranı (Overlay State)
-- Oyuncu 3 rastgele yükseltme kartından 1'ini dokunarak veya 1/2/3 tuşlarıyla seçer.

local Config = require("src.config")
local Button = require("src.ui.button")

local CardSelectState = {}
CardSelectState.__index = CardSelectState

function CardSelectState.new(app)
    return setmetatable({
        app = app,
        isOpaque = false,
        draft = {},
        buttons = {},
        onSelect = nil,
        animTime = 0,
    }, CardSelectState)
end

function CardSelectState:enter(params)
    self.draft = (params and params.draft) or {}
    self.onSelect = params and params.onSelect
    self.animTime = 0
    self.buttons = {}

    local cardW = 460
    local cardH = 112
    local x = (Config.SCREEN.VIRTUAL_WIDTH - cardW) / 2
    local startY = 270
    local gap = 22

    for i, card in ipairs(self.draft) do
        local idx = i
        local cardId = card.id
        local btn = Button.new({
            x = x,
            y = startY + (i - 1) * (cardH + gap),
            width = cardW,
            height = cardH,
            label = string.format("[%d] %s", idx, card.name),
            bgColor = { 0.09, 0.12, 0.19, 0.96 },
            accentColor = card.color or Config.COLORS.ABILITY_BLAST,
            onClick = function()
                self:chooseCard(cardId)
            end,
        })
        btn.cardDef = card
        btn.cardIndex = idx
        self.buttons[#self.buttons + 1] = btn
    end
end

function CardSelectState:chooseCard(cardId)
    if self.app.audioManager then
        self.app.audioManager:playSfx("powerup", 1.15)
    end
    local cb = self.onSelect
    self.app.stateManager:pop()
    if cb then
        cb(cardId)
    end
end

function CardSelectState:update(dt)
    self.animTime = self.animTime + (dt or 0)
end

function CardSelectState:draw()
    if not (love and love.graphics) then
        return
    end
    local vw = Config.SCREEN.VIRTUAL_WIDTH
    local vh = Config.SCREEN.VIRTUAL_HEIGHT

    love.graphics.setColor(0.02, 0.03, 0.07, 0.80)
    love.graphics.rectangle("fill", 0, 0, vw, vh)

    if self.app.fonts then
        self.app.fonts:set("title")
    end
    local pulse = 0.85 + 0.15 * math.sin(self.animTime * 6.0)
    love.graphics.setColor(0.20, 0.92, 1.0, pulse)
    love.graphics.printf("LEVEL UP!", 0, 148, vw, "center")

    if self.app.fonts then
        self.app.fonts:set("body")
    end
    love.graphics.setColor(Config.COLORS.TEXT_MUTED)
    love.graphics.printf("CHOOSE 1 UPGRADE (TAP OR 1 / 2 / 3)", 0, 198, vw, "center")

    for _, btn in ipairs(self.buttons) do
        local card = btn.cardDef
        local c = (card and card.color) or Config.COLORS.ABILITY_BLAST
        local bx, by, bw, bh = btn.x, btn.y, btn.width, btn.height

        -- Neon kart gövdesi
        love.graphics.setColor(c[1], c[2], c[3], btn.isHovered and 0.22 or 0.12)
        love.graphics.rectangle("fill", bx - 4, by - 4, bw + 8, bh + 8, 16, 16)

        love.graphics.setColor(0.08, 0.11, 0.18, 0.96)
        love.graphics.rectangle("fill", bx, by, bw, bh, 12, 12)

        love.graphics.setColor(c[1], c[2], c[3], 0.95)
        love.graphics.setLineWidth(2.5)
        love.graphics.rectangle("line", bx, by, bw, bh, 12, 12)
        love.graphics.setLineWidth(1)

        -- Sol renk çubuğu
        love.graphics.setColor(c[1], c[2], c[3], 0.90)
        love.graphics.rectangle("fill", bx + 10, by + 16, 6, bh - 32, 3, 3)

        if self.app.fonts then
            self.app.fonts:set("heading")
        end
        love.graphics.setColor(c[1], c[2], c[3], 1.0)
        love.graphics.print(string.format("[%d] %s", btn.cardIndex, card.name), bx + 28, by + 18)

        if self.app.fontManager then
            self.app.fontManager:set("body")
        end
        love.graphics.setColor(Config.COLORS.TEXT_PRIMARY)
        love.graphics.printf(card.desc or "", bx + 28, by + 56, bw - 44, "left")
    end
end

function CardSelectState:keypressed(key)
    if key == "1" and self.draft[1] then
        self:chooseCard(self.draft[1].id)
    elseif key == "2" and self.draft[2] then
        self:chooseCard(self.draft[2].id)
    elseif key == "3" and self.draft[3] then
        self:chooseCard(self.draft[3].id)
    end
end

function CardSelectState:mousemoved(vx, vy)
    for _, btn in ipairs(self.buttons) do
        btn:pointerMoved(vx, vy)
    end
end

function CardSelectState:mousepressed(vx, vy, button)
    if button ~= 1 then return end
    for _, btn in ipairs(self.buttons) do
        if btn:pointerPressed(vx, vy, "mouse") then
            return
        end
    end
end

function CardSelectState:mousereleased(vx, vy, button)
    if button ~= 1 then return end
    for _, btn in ipairs(self.buttons) do
        btn:pointerReleased(vx, vy, "mouse")
    end
end

function CardSelectState:touchpressed(id, vx, vy)
    for _, btn in ipairs(self.buttons) do
        if btn:pointerPressed(vx, vy, id) then
            return
        end
    end
end

function CardSelectState:touchreleased(id, vx, vy)
    for _, btn in ipairs(self.buttons) do
        btn:pointerReleased(vx, vy, id)
    end
end

return CardSelectState
