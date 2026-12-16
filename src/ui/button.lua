-- Modern Glassmorphic Arcade Buton Bileşeni
-- Masaüstü (Fare) + Mobil (Dokunmatik) uyumlu; 540 x 960 sanal koordinat sistemi, >=44px dokunma hedefi.

local Config = require("src.config")

local Button = {}
Button.__index = Button

function Button.new(opts)
    assert(type(opts) == "table", "Button.new requires options table")
    return setmetatable({
        x = opts.x or 0,
        y = opts.y or 0,
        width = opts.width or 200,
        height = opts.height or 52,
        label = opts.label or "Button",
        subtitle = opts.subtitle,
        onClick = opts.onClick,
        drawIcon = opts.drawIcon,
        bgColor = opts.bgColor or Config.COLORS.BOARD_TILE_B,
        hoverColor = opts.hoverColor or Config.COLORS.BOARD_BORDER,
        pressedColor = opts.pressedColor or Config.COLORS.SNAKE_BODY,
        borderColor = opts.borderColor or Config.COLORS.BOARD_BORDER,
        accentColor = opts.accentColor,
        textColor = opts.textColor or Config.COLORS.TEXT_PRIMARY,
        active = opts.active and true or false,
        disabled = opts.disabled and true or false,
        hovered = false,
        pressed = false,
        activePointerId = nil,
    }, Button)
end

function Button:contains(vx, vy)
    return vx >= self.x
        and vx <= self.x + self.width
        and vy >= self.y
        and vy <= self.y + self.height
end

function Button:pointerMoved(vx, vy)
    self.hovered = self:contains(vx, vy)
end

function Button:pointerPressed(vx, vy, pointerId)
    if self:contains(vx, vy) then
        self.pressed = true
        self.activePointerId = pointerId or "mouse"
        return true
    end
    return false
end

function Button:pointerReleased(vx, vy, pointerId)
    local id = pointerId or "mouse"
    if not self.pressed or self.activePointerId ~= id then
        return false
    end

    local inside = self:contains(vx, vy)
    self.pressed = false
    self.activePointerId = nil

    if inside and self.onClick then
        self.onClick(self)
        return true
    end
    return false
end

function Button:reset()
    self.hovered = false
    self.pressed = false
    self.activePointerId = nil
end

function Button:draw(font, subFont)
    if not (love and love.graphics) then
        return
    end

    local yOff = self.pressed and 2 or 0
    local x, y, w, h = self.x, self.y + yOff, self.width, self.height
    local radius = 12

    local fill = self.bgColor
    if self.pressed then
        fill = self.pressedColor
    elseif self.hovered then
        fill = self.hoverColor
    end

    local glowCol = self.accentColor or (self.active and Config.COLORS.SNAKE_HEAD) or (self.hovered and self.borderColor) or nil

    -- Yumuşak alt gölge (derinlik hissi)
    if not self.pressed then
        love.graphics.setColor(0, 0, 0, 0.36)
        love.graphics.rectangle("fill", x + 1, y + 4, w, h, radius, radius)
    end

    -- Aktif veya hover durumunda dış neon parıltı
    if glowCol and not self.disabled then
        local glowAlpha = self.active and 0.24 or 0.14
        love.graphics.setColor(glowCol[1], glowCol[2], glowCol[3], glowAlpha)
        love.graphics.rectangle("fill", x - 3, y - 3, w + 6, h + 6, radius + 3, radius + 3)
    end

    -- Ana gövde
    local alphaMult = self.disabled and 0.50 or 1.0
    love.graphics.setColor(fill[1], fill[2], fill[3], (fill[4] or 1.0) * alphaMult)
    love.graphics.rectangle("fill", x, y, w, h, radius, radius)

    -- Glassmorphic üst parlama bandı
    if not self.pressed then
        love.graphics.setColor(1, 1, 1, 0.09 * alphaMult)
        love.graphics.rectangle("fill", x + 3, y + 2, w - 6, h * 0.42, radius - 2, radius - 2)
    end

    -- Kenar çizgisi
    local bCol = (self.active and (self.accentColor or Config.COLORS.SNAKE_HEAD))
        or (self.hovered and (self.accentColor or Config.COLORS.TEXT_PRIMARY))
        or self.borderColor
    love.graphics.setColor(bCol[1], bCol[2], bCol[3], (self.active and 0.95 or 0.72) * alphaMult)
    love.graphics.setLineWidth(self.active and 2.4 or 1.6)
    love.graphics.rectangle("line", x, y, w, h, radius, radius)

    -- İçerik (ikon veya metin)
    local tc = self.textColor
    love.graphics.setColor(tc[1], tc[2], tc[3], (tc[4] or 1.0) * alphaMult)
    if self.drawIcon then
        self.drawIcon(self)
    else
        if font and love.graphics.setFont then
            love.graphics.setFont(font)
        end
        local activeFont = love.graphics.getFont()
        local fh = activeFont and activeFont:getHeight() or 14

        if self.subtitle then
            local textY = y + (h - fh) / 2 - 7
            love.graphics.printf(self.label, x + 6, textY, w - 12, "center")
            if subFont and love.graphics.setFont then
                love.graphics.setFont(subFont)
            end
            love.graphics.setColor(Config.COLORS.TEXT_MUTED[1], Config.COLORS.TEXT_MUTED[2], Config.COLORS.TEXT_MUTED[3], 0.9 * alphaMult)
            love.graphics.printf(self.subtitle, x + 6, textY + fh + 1, w - 12, "center")
        else
            local textY = y + (h - fh) / 2
            love.graphics.printf(self.label, x + 6, textY, w - 12, "center")
        end
    end
end

return Button
