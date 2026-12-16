-- Modern Görsel Efektler: Parçacıklar, Halka Dalgaları, Neon İz (Trail), Enerji Işınları,
-- Ekran Sarsıntısı, Çarpışma Flaşı, Yüzen Metinler ve Başarım Bildirimleri (Toast)
-- Kare başına yeni Image/Font tahsis etmez; headless testlerde güvenle çalışır.

local Config = require("src.config")

local Effects = {}
Effects.__index = Effects

local MAX_TRAIL_POINTS = 64

local function createParticleSystem()
    if not (love and love.graphics and love.image and love.image.newImageData) then
        return nil
    end
    local ok, ps = pcall(function()
        local imgData = love.image.newImageData(8, 8)
        imgData:mapPixel(function(x, y)
            local dx = (x + 0.5) - 4
            local dy = (y + 0.5) - 4
            local d = math.sqrt(dx * dx + dy * dy) / 4
            local a = math.max(0, 1 - d * d)
            return 1, 1, 1, a
        end)
        local img = love.graphics.newImage(imgData)
        local system = love.graphics.newParticleSystem(img, 256)
        system:setParticleLifetime(0.25, 0.65)
        system:setSpeed(50, 195)
        system:setSpread(math.pi * 2)
        system:setLinearDamping(3.2)
        system:setSizes(1.6, 1.0, 0.1)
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
        flashTimer = 0,
        flashDuration = 0,
        flashColor = { 1, 1, 1, 1 },
        flashMaxAlpha = 0.4,
        rings = {},
        trails = {},
        beams = {},
        floatingTexts = {},
        toasts = {},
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
    self.flashTimer = 0
    self.flashDuration = 0
    self.rings = {}
    self.trails = {}
    self.beams = {}
    self.floatingTexts = {}
    self.toasts = {}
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

function Effects:triggerFlash(color, duration, maxAlpha)
    self.flashColor = color or Config.COLORS.FOOD_STANDARD
    self.flashDuration = duration or 0.25
    self.flashTimer = self.flashDuration
    self.flashMaxAlpha = maxAlpha or 0.35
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
        1, 1, 1, 1.0,
        r, g, b, 0.85,
        r, g, b, 0.0
    )
    self.particleSystem:emit(count or 16)
end

function Effects:emitRing(x, y, color, maxRadius)
    self.rings[#self.rings + 1] = {
        x = x,
        y = y,
        color = color or Config.COLORS.TEXT_PRIMARY,
        elapsed = 0,
        duration = 0.45,
        startRadius = 6,
        maxRadius = maxRadius or 46,
    }
end

function Effects:addTrailPoint(x, y, color, radius, duration)
    if #self.trails >= MAX_TRAIL_POINTS then
        table.remove(self.trails, 1)
    end
    self.trails[#self.trails + 1] = {
        x = x,
        y = y,
        color = color or Config.COLORS.SNAKE_HEAD,
        radius = radius or 10,
        elapsed = 0,
        duration = duration or 0.38,
    }
end

function Effects:addBeam(x1, y1, x2, y2, color)
    self.beams[#self.beams + 1] = {
        x1 = x1,
        y1 = y1,
        x2 = x2,
        y2 = y2,
        color = color or Config.COLORS.POWERUP_MAGNET,
        elapsed = 0,
        duration = 0.28,
    }
end

function Effects:addFloatingText(x, y, text, color)
    self.floatingTexts[#self.floatingTexts + 1] = {
        x = x,
        y = y,
        text = tostring(text),
        color = color or Config.COLORS.TEXT_PRIMARY,
        elapsed = 0,
        duration = 0.88,
        riseSpeed = 42,
    }
end

function Effects:addToast(title, subtitle, color)
    self.toasts[#self.toasts + 1] = {
        title = tostring(title),
        subtitle = subtitle and tostring(subtitle) or nil,
        color = color or Config.COLORS.FOOD_GOLDEN,
        elapsed = 0,
        duration = 2.6,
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

    if self.flashTimer > 0 then
        self.flashTimer = math.max(0, self.flashTimer - dt)
    end

    if self.particleSystem then
        self.particleSystem:update(dt)
    end

    for i = #self.trails, 1, -1 do
        local tr = self.trails[i]
        tr.elapsed = tr.elapsed + dt
        if tr.elapsed >= tr.duration then
            table.remove(self.trails, i)
        end
    end

    for i = #self.beams, 1, -1 do
        local bm = self.beams[i]
        bm.elapsed = bm.elapsed + dt
        if bm.elapsed >= bm.duration then
            table.remove(self.beams, i)
        end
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

    for i = #self.toasts, 1, -1 do
        local toast = self.toasts[i]
        toast.elapsed = toast.elapsed + dt
        if toast.elapsed >= toast.duration then
            table.remove(self.toasts, i)
        end
    end
end

-- Yılanın arkasında kalan neon izleri çizer (SnakeRenderer'dan önce çağrılır)
function Effects:drawTrails()
    if not (love and love.graphics) or #self.trails == 0 then
        return
    end
    for i = 1, #self.trails do
        local tr = self.trails[i]
        local p = math.min(1, tr.elapsed / tr.duration)
        local inv = 1 - p
        local c = tr.color
        -- Dış yumuşak neon hale
        love.graphics.setColor(c[1], c[2], c[3], inv * 0.22)
        love.graphics.circle("fill", tr.x, tr.y, tr.radius * (0.65 + inv * 0.65))
        -- İç parlak çekirdek
        love.graphics.setColor(c[1], c[2], c[3], inv * 0.48)
        love.graphics.circle("fill", tr.x, tr.y, tr.radius * 0.55 * inv)
    end
end

function Effects:draw(fonts)
    if not (love and love.graphics) then
        return
    end

    -- Mıknatıs enerji ışınları
    for i = 1, #self.beams do
        local bm = self.beams[i]
        local p = math.min(1, bm.elapsed / bm.duration)
        local alpha = (1 - p) * 0.92
        local c = bm.color
        local mx = (bm.x1 + bm.x2) * 0.5 + math.sin(bm.elapsed * 45) * 6
        local my = (bm.y1 + bm.y2) * 0.5 + math.cos(bm.elapsed * 45) * 6

        love.graphics.setColor(c[1], c[2], c[3], alpha * 0.35)
        love.graphics.setLineWidth(7 * (1 - p * 0.4))
        love.graphics.line(bm.x1, bm.y1, mx, my, bm.x2, bm.y2)

        love.graphics.setColor(1, 1, 1, alpha)
        love.graphics.setLineWidth(2.2 * (1 - p * 0.4))
        love.graphics.line(bm.x1, bm.y1, mx, my, bm.x2, bm.y2)
    end

    -- Genişleyen çift halka dalgaları
    for i = 1, #self.rings do
        local ring = self.rings[i]
        local p = math.min(1, ring.elapsed / ring.duration)
        local ease = 1 - (1 - p) * (1 - p)
        local radius = ring.startRadius + (ring.maxRadius - ring.startRadius) * ease
        local alpha = (1 - p) * 0.85
        love.graphics.setColor(ring.color[1], ring.color[2], ring.color[3], alpha)
        love.graphics.setLineWidth(3.2 * (1 - p * 0.6))
        love.graphics.circle("line", ring.x, ring.y, radius)

        love.graphics.setColor(1, 1, 1, alpha * 0.45)
        love.graphics.setLineWidth(1.2)
        love.graphics.circle("line", ring.x, ring.y, radius * 0.72)
    end

    -- Parçacıklar
    if self.particleSystem then
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(self.particleSystem, 0, 0)
    end

    -- Yüzen metinler (pop-in ölçek hissiyle)
    if fonts then fonts:set("body") end
    local boxW = 220
    for i = 1, #self.floatingTexts do
        local ft = self.floatingTexts[i]
        local p = math.min(1, ft.elapsed / ft.duration)
        local alpha = 1 - (p * p)
        love.graphics.setColor(0, 0, 0, alpha * 0.65)
        love.graphics.printf(ft.text, ft.x - boxW / 2 + 1.5, ft.y + 1.5, boxW, "center")
        love.graphics.setColor(ft.color[1], ft.color[2], ft.color[3], alpha)
        love.graphics.printf(ft.text, ft.x - boxW / 2, ft.y, boxW, "center")
    end
end

-- Ekran flaşı ve üst toast bildirimleri (kamera sarsıntısı dışında çizilir)
function Effects:drawOverlay(fonts)
    if not (love and love.graphics) then
        return
    end

    if self.flashTimer > 0 and self.flashDuration > 0 then
        local ratio = self.flashTimer / self.flashDuration
        local c = self.flashColor
        love.graphics.setColor(c[1], c[2], c[3], ratio * self.flashMaxAlpha)
        love.graphics.rectangle("fill", 0, 0, Config.SCREEN.VIRTUAL_WIDTH, Config.SCREEN.VIRTUAL_HEIGHT)
    end

    -- Üstten kayan Başarım / Görev Toast'ları
    if #self.toasts > 0 then
        local vw = Config.SCREEN.VIRTUAL_WIDTH
        local toast = self.toasts[1]
        local p = toast.elapsed / toast.duration
        local slide = 1.0
        if p < 0.12 then
            slide = p / 0.12
        elseif p > 0.85 then
            slide = math.max(0, (1 - p) / 0.15)
        end
        local tw = 340
        local th = 54
        local tx = (vw - tw) * 0.5
        local ty = 128 - (1 - slide) * 40
        local c = toast.color

        love.graphics.setColor(0.06, 0.08, 0.13, 0.92 * slide)
        love.graphics.rectangle("fill", tx, ty, tw, th, 12, 12)
        love.graphics.setColor(c[1], c[2], c[3], 0.9 * slide)
        love.graphics.setLineWidth(2)
        love.graphics.rectangle("line", tx, ty, tw, th, 12, 12)

        if fonts then fonts:set("small") end
        love.graphics.setColor(c[1], c[2], c[3], slide)
        love.graphics.printf(toast.title, tx + 10, ty + 8, tw - 20, "center")
        if toast.subtitle then
            love.graphics.setColor(Config.COLORS.TEXT_PRIMARY[1], Config.COLORS.TEXT_PRIMARY[2], Config.COLORS.TEXT_PRIMARY[3], 0.9 * slide)
            love.graphics.printf(toast.subtitle, tx + 10, ty + 28, tw - 20, "center")
        end
    end
end

return Effects
