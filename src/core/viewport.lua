-- Faz 3: Sanal Çözünürlük, Ölçekleme ve Mobil Safe Area Yöneticisi
-- Sanal alan: 540 x 960 (Config.SCREEN)

local Config = require("src.config")

local Viewport = {}
Viewport.__index = Viewport

function Viewport.new(virtualWidth, virtualHeight)
    local vw = virtualWidth or Config.SCREEN.VIRTUAL_WIDTH
    local vh = virtualHeight or Config.SCREEN.VIRTUAL_HEIGHT
    assert(vw > 0 and vh > 0, "Viewport virtual dimensions must be positive")

    local self = setmetatable({
        virtualWidth = vw,
        virtualHeight = vh,
        windowWidth = vw,
        windowHeight = vh,
        safeX = 0,
        safeY = 0,
        safeW = vw,
        safeH = vh,
        scale = 1,
        offsetX = 0,
        offsetY = 0,
    }, Viewport)

    return self
end

function Viewport:update(w, h, safeX, safeY, safeW, safeH)
    if (not w or not h) and love and love.graphics and love.graphics.getDimensions then
        w, h = love.graphics.getDimensions()
    end
    w = w or self.windowWidth
    h = h or self.windowHeight

    if not safeX or not safeY or not safeW or not safeH then
        if love and love.window and love.window.getSafeArea then
            safeX, safeY, safeW, safeH = love.window.getSafeArea()
        else
            safeX, safeY, safeW, safeH = 0, 0, w, h
        end
    end

    self.windowWidth = w
    self.windowHeight = h

    -- Pencere simge durumuna küçültüldüğünde (0x0) sıfıra bölünme koruması
    if safeW <= 0 or safeH <= 0 then
        return
    end

    self.safeX = safeX
    self.safeY = safeY
    self.safeW = safeW
    self.safeH = safeH

    self.scale = math.min(safeW / self.virtualWidth, safeH / self.virtualHeight)
    self.offsetX = safeX + (safeW - self.virtualWidth * self.scale) / 2
    self.offsetY = safeY + (safeH - self.virtualHeight * self.scale) / 2
end

function Viewport:toVirtual(screenX, screenY)
    local vx = (screenX - self.offsetX) / self.scale
    local vy = (screenY - self.offsetY) / self.scale
    return vx, vy
end

function Viewport:toScreen(virtualX, virtualY)
    local sx = self.offsetX + virtualX * self.scale
    local sy = self.offsetY + virtualY * self.scale
    return sx, sy
end

function Viewport:isInsideVirtual(vx, vy)
    return vx >= 0 and vx <= self.virtualWidth and vy >= 0 and vy <= self.virtualHeight
end

function Viewport:beginDraw()
    if not (love and love.graphics) then
        return
    end
    love.graphics.push()
    local scissorW = math.max(0, math.floor(self.virtualWidth * self.scale + 0.5))
    local scissorH = math.max(0, math.floor(self.virtualHeight * self.scale + 0.5))
    love.graphics.setScissor(
        math.floor(self.offsetX + 0.5),
        math.floor(self.offsetY + 0.5),
        scissorW,
        scissorH
    )
    love.graphics.translate(self.offsetX, self.offsetY)
    love.graphics.scale(self.scale, self.scale)
end

function Viewport:endDraw()
    if not (love and love.graphics) then
        return
    end
    love.graphics.setScissor()
    love.graphics.pop()
end

return Viewport
