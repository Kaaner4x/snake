-- Modern Canlı Yılan Çizim Katmanı (SnakeRenderer)
-- Organik kesintisiz gövde bağlantıları, 6 yılan skini (Classic/Neon/Ice/Fire/Rainbow/Retro),
-- Kalkan balonu, Mıknatıs alanı, Hayalet parlaması, göz parıltısı ve dil animasyonu.

local Config = require("src.config")
local Progression = require("src.game.progression")

local SnakeRenderer = {}
SnakeRenderer.__index = SnakeRenderer

local function lerp(a, b, t)
    return a + (b - a) * t
end

function SnakeRenderer.hsvToRgb(h, s, v)
    h = (h % 1.0) * 6.0
    local i = math.floor(h)
    local f = h - i
    local p = v * (1 - s)
    local q = v * (1 - f * s)
    local t = v * (1 - (1 - f) * s)
    if i == 0 then return v, t, p
    elseif i == 1 then return q, v, p
    elseif i == 2 then return p, v, t
    elseif i == 3 then return p, q, v
    elseif i == 4 then return t, p, v
    else return v, p, q end
end

function SnakeRenderer.new()
    return setmetatable({}, SnakeRenderer)
end

local function isNearFood(head, food, bonusItem)
    if not head then
        return false
    end
    if food then
        local dist = math.abs(head.col - food.col) + math.abs(head.row - food.row)
        if dist <= 2 then
            return true
        end
    end
    if bonusItem and bonusItem.id == "golden_food" then
        local dist = math.abs(head.col - bonusItem.col) + math.abs(head.row - bonusItem.row)
        if dist <= 2 then
            return true
        end
    end
    return false
end

local function drawEyesAndTongue(cx, cy, cellSize, direction, nearFood, elapsedTime, alphaMult)
    local eyeForward = cellSize * 0.16
    local eyeSide = cellSize * 0.22
    local dx, dy = 1, 0
    if direction == "left" then dx, dy = -1, 0
    elseif direction == "up" then dx, dy = 0, -1
    elseif direction == "down" then dx, dy = 0, 1 end

    -- Yeme yaklaşınca hareketli çatallı dil
    if nearFood then
        local flick = 0.5 + 0.5 * math.sin((elapsedTime or 0) * 20.0)
        local tongueLen = 5 + flick * 4.5
        local tx0 = cx + dx * (cellSize * 0.42)
        local ty0 = cy + dy * (cellSize * 0.42)
        local tx1 = tx0 + dx * tongueLen
        local ty1 = ty0 + dy * tongueLen
        love.graphics.setColor(0.98, 0.25, 0.42, alphaMult)
        love.graphics.setLineWidth(2.2)
        love.graphics.line(tx0, ty0, tx1, ty1)
        local px, py = -dy, dx
        love.graphics.line(tx1, ty1, tx1 + (dx * 2.8 + px * 2.8), ty1 + (dy * 2.8 + py * 2.8))
        love.graphics.line(tx1, ty1, tx1 + (dx * 2.8 - px * 2.8), ty1 + (dy * 2.8 - py * 2.8))
    end

    -- Göz konumları
    local px, py = -dy, dx
    local e1x = cx + dx * eyeForward + px * eyeSide
    local e1y = cy + dy * eyeForward + py * eyeSide
    local e2x = cx + dx * eyeForward - px * eyeSide
    local e2y = cy + dy * eyeForward - py * eyeSide

    love.graphics.setColor(0.98, 0.99, 1.0, alphaMult)
    love.graphics.circle("fill", e1x, e1y, 3.6)
    love.graphics.circle("fill", e2x, e2y, 3.6)

    love.graphics.setColor(0.05, 0.07, 0.12, alphaMult)
    love.graphics.circle("fill", e1x + dx * 1.2, e1y + dy * 1.2, 1.8)
    love.graphics.circle("fill", e2x + dx * 1.2, e2y + dy * 1.2, 1.8)

    -- Küçük parlak göz ışığı
    love.graphics.setColor(1, 1, 1, 0.9 * alphaMult)
    love.graphics.circle("fill", e1x + dx * 0.3 - 0.8, e1y + dy * 0.3 - 0.8, 0.9)
    love.graphics.circle("fill", e2x + dx * 0.3 - 0.8, e2y + dy * 0.3 - 0.8, 0.9)
end

local function resolveSegmentColor(skin, index, count, elapsedTime, ghostActive)
    if ghostActive then
        local gc = Config.COLORS.POWERUP_GHOST
        return gc[1], gc[2], gc[3]
    end

    local ratio = (count > 1) and ((index - 1) / (count - 1)) or 0
    if skin.style == "rainbow" then
        local hue = ((elapsedTime or 0) * 0.35 + ratio * 0.75) % 1.0
        return SnakeRenderer.hsvToRgb(hue, 0.85, 0.98)
    elseif skin.style == "fire" then
        local r = lerp(skin.head[1], 0.82, ratio)
        local g = lerp(skin.head[2], 0.16, ratio)
        local b = lerp(skin.head[3], 0.08, ratio)
        return r, g, b
    elseif skin.style == "neon" then
        local r = lerp(skin.head[1], skin.body[1], ratio)
        local g = lerp(skin.head[2], skin.body[2], ratio)
        local b = lerp(skin.head[3], skin.body[3], ratio)
        return r, g, b
    else
        local base = (index == 1) and skin.head or skin.body
        local shade = 1.0 - ratio * 0.24
        return base[1] * shade, base[2] * shade, base[3] * shade
    end
end

function SnakeRenderer:draw(snake, alpha, opts)
    if not (love and love.graphics) then
        return
    end

    opts = opts or {}
    local layout = Config.LAYOUT.BOARD
    local cellSize = Config.GRID.CELL_SIZE
    local segments = snake.segments
    local prevSegments = snake.prevSegments
    local count = #segments
    if count == 0 then
        return
    end

    local t = snake.wrappedLastTick and 1 or (alpha or 1)
    local elapsedTime = opts.elapsedTime or 0
    local ghostActive = opts.ghostActive and true or false
    local ghostWarning = opts.ghostWarning and true or false
    local slowActive = opts.slowActive and true or false
    local doubleActive = opts.doubleActive and true or false
    local magnetActive = opts.magnetActive and true or false
    local shieldActive = opts.shieldActive and true or false
    local shieldInvuln = opts.shieldInvuln and true or false
    local skin = Progression.getSkin(opts.skinId)

    local alphaMult = 1.0
    if ghostActive then
        alphaMult = 0.64
        if ghostWarning then
            alphaMult = (math.sin(elapsedTime * 22.0) >= 0) and 0.80 or 0.25
        end
    elseif shieldInvuln then
        alphaMult = (math.sin(elapsedTime * 28.0) >= 0) and 1.0 or 0.45
    end

    -- 1. İnterpole edilmiş merkez konumlarını hesapla
    local centers = {}
    for i = 1, count do
        local curr = segments[i]
        local prev = prevSegments[i] or curr
        local useLerp = (math.abs(curr.col - prev.col) + math.abs(curr.row - prev.row)) <= 1
        local drawCol = useLerp and lerp(prev.col, curr.col, t) or curr.col
        local drawRow = useLerp and lerp(prev.row, curr.row, t) or curr.row
        centers[i] = {
            x = layout.x + (drawCol - 0.5) * cellSize,
            y = layout.y + (drawRow - 0.5) * cellSize,
            col = drawCol,
            row = drawRow,
        }
    end

    -- 2. Mıknatıs aktifken baş çevresinde nabız atan manyetik menzil halkası
    if magnetActive and centers[1] then
        local hx, hy = centers[1].x, centers[1].y
        local mc = Config.COLORS.POWERUP_MAGNET
        local pulse = (elapsedTime * 1.8) % 1.0
        local maxR = cellSize * 2.25
        love.graphics.setColor(mc[1], mc[2], mc[3], 0.10)
        love.graphics.circle("fill", hx, hy, maxR * 0.92)
        love.graphics.setColor(mc[1], mc[2], mc[3], (1 - pulse) * 0.55)
        love.graphics.setLineWidth(2)
        love.graphics.circle("line", hx, hy, maxR * (0.35 + pulse * 0.65))
    end

    -- 3. Kuyruktan başa organik gövde çizimi
    local isRetro = (skin.style == "retro")
    for i = count, 1, -1 do
        local c = centers[i]
        local tailRatio = (count > 1) and ((i - 1) / (count - 1)) or 0
        local radius = (i == 1) and (cellSize * 0.44) or (cellSize * (0.41 - tailRatio * 0.11))
        local r, g, b = resolveSegmentColor(skin, i, count, elapsedTime, ghostActive)

        -- Neon / Fire / Rainbow / Ghost dış parıltısı
        if skin.style == "neon" or skin.style == "fire" or skin.style == "rainbow" or ghostActive then
            love.graphics.setColor(r, g, b, 0.20 * alphaMult)
            love.graphics.circle("fill", c.x, c.y, radius + 4.5)
        end

        -- Komşu segment ile kesintisiz kapsül bağlantısı (wrap/portal sıçraması yoksa)
        if not isRetro and i < count then
            local nextC = centers[i + 1]
            local dist = math.abs(c.x - nextC.x) + math.abs(c.y - nextC.y)
            if dist <= cellSize * 1.45 then
                love.graphics.setColor(r, g, b, alphaMult * (ghostActive and 0.85 or 1.0))
                love.graphics.setLineWidth(radius * 1.88)
                love.graphics.line(c.x, c.y, nextC.x, nextC.y)
            end
        end

        -- Ana segment
        love.graphics.setColor(r, g, b, alphaMult * (ghostActive and 0.88 or 1.0))
        if isRetro then
            local side = radius * 1.92
            love.graphics.rectangle("fill", c.x - side / 2, c.y - side / 2, side, side, 2, 2)
            love.graphics.setColor(1, 1, 1, 0.18 * alphaMult)
            love.graphics.rectangle("fill", c.x - side / 2 + 2, c.y - side / 2 + 2, side - 4, 3)
        else
            love.graphics.circle("fill", c.x, c.y, radius)
            -- Hafif parlak üst yansıma (modern 3D derinlik)
            if i == 1 or (i % 2 == 1) then
                love.graphics.setColor(1, 1, 1, (skin.style == "crystal" and 0.34 or 0.16) * alphaMult)
                love.graphics.circle("fill", c.x - radius * 0.22, c.y - radius * 0.25, radius * 0.36)
            end
        end

        -- Power-up aktifken baş çevresinde vurgu halkası
        if i == 1 and (doubleActive or slowActive) and not ghostActive then
            local accent = doubleActive and Config.COLORS.POWERUP_DOUBLE or Config.COLORS.POWERUP_SLOW
            love.graphics.setColor(accent[1], accent[2], accent[3], 0.9)
            love.graphics.setLineWidth(2.2)
            love.graphics.circle("line", c.x, c.y, radius + 2.5)
        end
    end

    -- 4. Kalkan enerji balonu (baş çevresinde)
    if (shieldActive or shieldInvuln) and centers[1] then
        local hx, hy = centers[1].x, centers[1].y
        local sc = Config.COLORS.POWERUP_SHIELD
        local sPulse = 1 + 0.06 * math.sin(elapsedTime * 10.0)
        local sr = cellSize * 0.56 * sPulse
        love.graphics.setColor(sc[1], sc[2], sc[3], shieldInvuln and 0.28 or 0.16)
        love.graphics.circle("fill", hx, hy, sr)
        love.graphics.setColor(sc[1], sc[2], sc[3], 0.90)
        love.graphics.setLineWidth(2.2)
        love.graphics.circle("line", hx, hy, sr)
    end

    -- 5. Gözler ve dil
    if centers[1] then
        local nearFood = isNearFood(snake:getHead(), opts.food, opts.bonusItem)
        drawEyesAndTongue(centers[1].x, centers[1].y, cellSize, snake.direction, nearFood, elapsedTime, math.min(1, alphaMult + 0.25))
    end
end

-- SkinsState ve MenuState için canlı dalgalanan mini yılan önizlemesi
function SnakeRenderer.drawDecorativeSnake(cx, cy, length, segSpacing, segRadius, skinId, elapsedTime, waveAmp)
    if not (love and love.graphics) then
        return
    end
    local skin = Progression.getSkin(skinId)
    local t = elapsedTime or 0
    local amp = waveAmp or 6
    local startX = cx + ((length - 1) * segSpacing) * 0.5

    local pts = {}
    for i = 1, length do
        pts[i] = {
            x = startX - (i - 1) * segSpacing,
            y = cy + math.sin(t * 4.2 - i * 0.65) * amp,
        }
    end

    for i = length, 1, -1 do
        local p = pts[i]
        local ratio = (length > 1) and ((i - 1) / (length - 1)) or 0
        local r = segRadius * (1.0 - ratio * 0.28)
        local cr, cg, cb = resolveSegmentColor(skin, i, length, t, false)

        if skin.style == "neon" or skin.style == "fire" or skin.style == "rainbow" then
            love.graphics.setColor(cr, cg, cb, 0.24)
            love.graphics.circle("fill", p.x, p.y, r + 4)
        end

        if skin.style ~= "retro" and i < length then
            love.graphics.setColor(cr, cg, cb, 1.0)
            love.graphics.setLineWidth(r * 1.85)
            love.graphics.line(p.x, p.y, pts[i + 1].x, pts[i + 1].y)
        end

        love.graphics.setColor(cr, cg, cb, 1.0)
        if skin.style == "retro" then
            love.graphics.rectangle("fill", p.x - r, p.y - r, r * 2, r * 2, 2, 2)
        else
            love.graphics.circle("fill", p.x, p.y, r)
            if i == 1 or i % 2 == 1 then
                love.graphics.setColor(1, 1, 1, 0.22)
                love.graphics.circle("fill", p.x - r * 0.25, p.y - r * 0.25, r * 0.32)
            end
        end
    end

    if pts[1] then
        drawEyesAndTongue(pts[1].x, pts[1].y, segRadius * 2.1, "right", false, t, 1.0)
    end
end

return SnakeRenderer
