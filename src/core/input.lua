-- Faz 3: Girdi Soyutlama Katmanı (Klavye + Dokunmatik Swipe + D-Pad)
-- Saf Lua (LÖVE bağımsız, birim test edilebilir)

local Config = require("src.config")

local Input = {}
Input.__index = Input

local KEY_TO_DIRECTION = {
    up = "up",
    w = "up",
    down = "down",
    s = "down",
    left = "left",
    a = "left",
    right = "right",
    d = "right",
}

local KEY_TO_ACTION = {
    p = "pause",
    escape = "back",
    acback = "back",
    ["return"] = "confirm",
    kpenter = "confirm",
    space = "confirm",
}

local VALID_DIRECTIONS = {
    up = true,
    down = true,
    left = true,
    right = true,
}

function Input.new(opts)
    opts = opts or {}
    return setmetatable({
        controlMode = opts.controlMode or Config.CONTROLS.DEFAULT_MODE,
        swipeThreshold = opts.swipeThreshold or Config.CONTROLS.SWIPE_THRESHOLD_PX,
        onDirection = opts.onDirection,
        onAction = opts.onAction,
        activeTouchId = nil,
        touchStartX = 0,
        touchStartY = 0,
    }, Input)
end

function Input:setControlMode(mode)
    if mode == "swipe" or mode == "dpad" then
        self.controlMode = mode
        self:resetTouch()
    end
end

function Input:setCallbacks(onDirection, onAction)
    self.onDirection = onDirection
    self.onAction = onAction
end

function Input:resetTouch()
    self.activeTouchId = nil
    self.touchStartX = 0
    self.touchStartY = 0
end

function Input:emitDirection(dir)
    if not VALID_DIRECTIONS[dir] then
        return nil
    end
    if self.onDirection then
        self.onDirection(dir)
    end
    return dir
end

function Input:emitAction(action)
    if self.onAction then
        self.onAction(action)
    end
    return action
end

function Input:triggerDirection(dir)
    return self:emitDirection(dir)
end

function Input:keypressed(key)
    local dir = KEY_TO_DIRECTION[key]
    if dir then
        return "direction", self:emitDirection(dir)
    end

    local action = KEY_TO_ACTION[key]
    if action then
        return "action", self:emitAction(action)
    end

    return nil, nil
end

function Input:touchpressed(id, vx, vy)
    if self.controlMode ~= "swipe" then
        return nil
    end
    if self.activeTouchId ~= nil then
        return nil
    end
    self.activeTouchId = id
    self.touchStartX = vx
    self.touchStartY = vy
    return nil
end

function Input:touchmoved(id, vx, vy)
    if self.controlMode ~= "swipe" then
        return nil
    end
    if self.activeTouchId == nil or self.activeTouchId ~= id then
        return nil
    end

    local dx = vx - self.touchStartX
    local dy = vy - self.touchStartY
    local absDx = math.abs(dx)
    local absDy = math.abs(dy)

    if absDx < self.swipeThreshold and absDy < self.swipeThreshold then
        return nil
    end

    local dir
    if absDx >= absDy then
        dir = dx > 0 and "right" or "left"
    else
        dir = dy > 0 and "down" or "up"
    end

    -- Parmağı kaldırmadan ardışık dönüş yapabilmek için referans noktayı güncelle
    self.touchStartX = vx
    self.touchStartY = vy

    return self:emitDirection(dir)
end

function Input:touchreleased(id, vx, vy)
    if self.activeTouchId == nil or self.activeTouchId ~= id then
        return nil
    end

    local dir = nil
    if self.controlMode == "swipe" and vx and vy then
        dir = self:touchmoved(id, vx, vy)
    end

    self:resetTouch()
    return dir
end

return Input
