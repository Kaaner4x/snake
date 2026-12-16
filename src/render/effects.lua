-- Faz 4: Görsel Efektler (Parçacıklar, Halka Dalgaları, Ekran Sarsıntısı, Yüzen Metinler)
-- Kare başına yeni kaynak (Image/Font) tahsis etmez; headless testlerde güvenle çalışır.

local Config = require("src.config")

local Effects = {}
Effects.__index = Effects

local function createParticleSystem()
    if not (love and love.graphics and love.image and love.image.newImageData) then
        return nil
    end
    local ok, ps = pcall(function()
        local imgData = love.image.newImageData(4, 4)
        imgData:mapPixel(function() return 1, 1, 1, 1 end)
        local img = love.graphics.newImage(imgData)
        local system = love.graphics.newParticleSystem(img, 128)
        system:setParticleLifetime(0.25, 0.55)
        system:setSpeed(45, 165)
        system:setSpread(math.pi * 2)
        system:setLinearDamping(3.5)
        system:setSizes(1.4, 0.9, 0.15)
        return system
    end)
    if ok then
        return ps
    end
    return nil
end

function Effects.new()
    return setmetatable({
        particleSystem = createParticleSystem(),
        shakeTimer = 0,
        shakeDuration = 0,
        shakeMagnitude = 0,
        shakeSeed = 0,
        rings = {},
        floatingTexts = {},
    }, Effects)
end

function Effects.cellCenter(col, row)
    local layout = Config.LAYOUT.BOARD
    local cell = Config.GRID.CELL_SIZE
    return layout.x + (col - 0.5) * cell, layout.y + (row - 0.5) * cell
end

function Effects:clear()
    self.shakeTimer = 0
    self.shakeDuration = 0
    self.shakeMagnitude = 0
    self.rings = {}
    self.floatingTexts = {}
    if self.particleSystem then
        self.particleSystem:reset()
    end
end

function Effects:triggerShake(duration, magnitude)
    duration = duration or 0.18
    magnitude = magnitude or 5
    if duration > self.shakeTimer then
        self.shakeTimer = duration
        self.shakeDuration = duration
    end
    if magnitude > self.shakeMagnitude then
        self.shakeMagnitude = magnitude
    end
end

function Effects:getShakeOffset()
    if self.shakeTimer <= 0 or self.shakeDuration <= 0 then
        return 0, 0
    end
    local ratio = self.shakeTimer / self.shakeDuration
    local amp = self.shakeMagnitude * ratio
    local dx = math.sin(self.shakeSeed * 57.3) * amp
    local dy = math.cos(self.shakeSeed * 73.1) * amp
    return dx, dy
end

function Effects:emitBurst(x, y, color, count)
    if not self.particleSystem then
        return
    end
    local r = (color and color[1]) or 1
    local g = (color and color[2]) or 1
    local b = (color and color[3]) or 1
    self.particleSystem:setPosition(x, y)
    self.particleSystem:setColors(
        r, g, b, 1.0,
        r, g, b, 0.7,
        r, g, b, 0.0
    )
    self.particleSystem:emit(count or 14)
end

function Effects:emitRing(x, y, color, maxRadius)
    self.rings[#self.rings + 1] = {
        x = x,
        y = y,
        color = color or Config.COLORS.TEXT_PRIMARY,
        elapsed = 0,
        duration = 0.42,
        startRadius = 6,
        maxRadius = maxRadius or 44,
    }
end

function Effects:addFloatingText(x, y, text, color)
    self.floatingTexts[#self.floatingTexts + 1] = {
        x = x,
        y = y,
        text = tostring(text),
        color = color or Config.COLORS.TEXT_PRIMARY,
        elapsed = 0,
        duration = 0.85,
        riseSpeed = 38,
    }
end

function Effects:update(dt)
    if type(dt) ~= "number" or dt <= 0 or dt ~= dt then
        return
    end

    if self.shakeTimer > 0 then
        self.shakeTimer = math.max(0, self.shakeTimer - dt)
        self.shakeSeed = self.shakeSeed + dt
        if self.shakeTimer == 0 then
            self.shakeMagnitude = 0
            self.shakeDuration = 0
        end
    end

    if self.particleSystem then
        self.particleSystem:update(dt)
    end

    for i = #self.rings, 1, -1 do
        local ring = self.rings[i]
        ring.elapsed = ring.elapsed + dt
        if ring.elapsed >= ring.duration then
            table.remove(self.rings, i)
        end
    end

    for i = #self.floatingTexts, 1, -1 do
        local ft = self.floatingTexts[i]
        ft.elapsed = ft.elapsed + dt
        ft.y = ft.y - ft.riseSpeed * dt
        if ft.elapsed >= ft.duration then
            table.remove(self.floatingTexts, i)
        end
    end
end

function Effects:draw(fonts)
    if not (love and love.graphics) then
        return
    end

    -- Genişleyen halka dalgaları
    for i = 1, #self.rings do
        local ring = self.rings[i]
        local p = math.min(1, ring.elapsed / ring.duration)
        local radius = ring.startRadius + (ring.maxRadius - ring.startRadius) * p
        local alpha = (1 - p) * 0.85
        love.graphics.setColor(ring.color[1], ring.color[2], ring.color[3], alpha)
        love.graphics.setLineWidth(3 * (1 - p * 0.6))
        love.graphics.circle("line", ring.x, ring.y, radius)
    end

    -- Parçacıklar
    if self.particleSystem then
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(self.particleSystem, 0, 0)
    end

    -- Yüzen metinler
    if fonts then fonts:set("body") end
    local boxW = 180
    for i = 1, #self.floatingTexts do
        local ft = self.floatingTexts[i]
        local p = math.min(1, ft.elapsed / ft.duration)
        local alpha = 1 - (p * p)
        love.graphics.setColor(0, 0, 0, alpha * 0.55)
        love.graphics.printf(ft.text, ft.x - boxW / 2 + 1, ft.y + 1, boxW, "center")
        love.graphics.setColor(ft.color[1], ft.color[2], ft.color[3], alpha)
        love.graphics.printf(ft.text, ft.x - boxW / 2, ft.y, boxW, "center")
    end
end

return Effects
