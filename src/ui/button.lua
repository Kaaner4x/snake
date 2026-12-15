-- Faz 3: Masaüstü (Fare) + Mobil (Dokunmatik) Uyumlu Buton Bileşeni
-- Sanal koordinat sisteminde (540 x 960) çalışır.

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
        onClick = opts.onClick,
        bgColor = opts.bgColor or Config.COLORS.BOARD_TILE_B,
        hoverColor = opts.hoverColor or Config.COLORS.BOARD_BORDER,
        pressedColor = opts.pressedColor or Config.COLORS.SNAKE_BODY,
        borderColor = opts.borderColor or Config.COLORS.BOARD_BORDER,
        textColor = opts.textColor or Config.COLORS.TEXT_PRIMARY,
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

function Button:draw()
    if not (love and love.graphics) then
        return
    end

    local fill = self.bgColor
    if self.pressed then
        fill = self.pressedColor
    elseif self.hovered then
        fill = self.hoverColor
    end

    love.graphics.setColor(fill)
    love.graphics.rectangle("fill", self.x, self.y, self.width, self.height, 8, 8)

    love.graphics.setColor(self.borderColor)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", self.x, self.y, self.width, self.height, 8, 8)

    love.graphics.setColor(self.textColor)
    local font = love.graphics.getFont()
    local textY = self.y + (self.height - font:getHeight()) / 2
    love.graphics.printf(self.label, self.x, textY, self.width, "center")
end

return Button
