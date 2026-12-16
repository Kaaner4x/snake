-- Faz 4: Canlı Yılan Çizim Katmanı (SnakeRenderer)
-- Fixed Timestep alpha enterpolasyonu (lerp), yöne bakan gözler, yeme yaklaşınca dil animasyonu,
-- Hayalet modu yarı saydam parlama ve süre bitişi yanıp sönme uyarısı.

local Config = require("src.config")

local SnakeRenderer = {}
SnakeRenderer.__index = SnakeRenderer

local function lerp(a, b, t)
    return a + (b - a) * t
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
    local eyeSide = cellSize * 0.21
    local dx, dy = 1, 0
    if direction == "left" then dx, dy = -1, 0
    elseif direction == "up" then dx, dy = 0, -1
    elseif direction == "down" then dx, dy = 0, 1 end

    -- Yeme yaklaşınca hareketli çatallı dil
    if nearFood then
        local flick = 0.5 + 0.5 * math.sin((elapsedTime or 0) * 18.0)
        local tongueLen = 5 + flick * 4
        local tx0 = cx + dx * (cellSize * 0.42)
        local ty0 = cy + dy * (cellSize * 0.42)
        local tx1 = tx0 + dx * tongueLen
        local ty1 = ty0 + dy * tongueLen
        love.graphics.setColor(0.957, 0.247, 0.369, alphaMult)
        love.graphics.setLineWidth(2)
        love.graphics.line(tx0, ty0, tx1, ty1)
        -- Çatal uçları
        local px, py = -dy, dx
        love.graphics.line(tx1, ty1, tx1 + (dx * 2.5 + px * 2.5), ty1 + (dy * 2.5 + py * 2.5))
        love.graphics.line(tx1, ty1, tx1 + (dx * 2.5 - px * 2.5), ty1 + (dy * 2.5 - py * 2.5))
    end

    -- Göz konumları (yöne göre dik eksende simetrik)
    local px, py = -dy, dx
    local e1x = cx + dx * eyeForward + px * eyeSide
    local e1y = cy + dy * eyeForward + py * eyeSide
    local e2x = cx + dx * eyeForward - px * eyeSide
    local e2y = cy + dy * eyeForward - py * eyeSide

    love.graphics.setColor(0.97, 0.99, 1.0, alphaMult)
    love.graphics.circle("fill", e1x, e1y, 3.3)
    love.graphics.circle("fill", e2x, e2y, 3.3)

    love.graphics.setColor(0.06, 0.08, 0.12, alphaMult)
    love.graphics.circle("fill", e1x + dx * 1.1, e1y + dy * 1.1, 1.6)
    love.graphics.circle("fill", e2x + dx * 1.1, e2y + dy * 1.1, 1.6)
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

    local alphaMult = 1.0
    if ghostActive then
        alphaMult = 0.62
        if ghostWarning then
            alphaMult = (math.sin(elapsedTime * 22.0) >= 0) and 0.78 or 0.25
        end
    end

    local headColor = ghostActive and Config.COLORS.POWERUP_GHOST or Config.COLORS.SNAKE_HEAD
    local bodyColor = ghostActive and Config.COLORS.POWERUP_GHOST or Config.COLORS.SNAKE_BODY
    local headCenterX, headCenterY = nil, nil

    for i = count, 1, -1 do
        local curr = segments[i]
        local prev = prevSegments[i] or curr

        -- Wrap-around veya 1 hücreden büyük sıçramalarda enterpolasyonu atla
        local useLerp = (math.abs(curr.col - prev.col) + math.abs(curr.row - prev.row)) <= 1
        local drawCol = useLerp and lerp(prev.col, curr.col, t) or curr.col
        local drawRow = useLerp and lerp(prev.row, curr.row, t) or curr.row

        local x = layout.x + (drawCol - 1) * cellSize
        local y = layout.y + (drawRow - 1) * cellSize

        -- Kuyruğa doğru hafif incelme ve renk geçişi
        local tailRatio = (count > 1) and ((i - 1) / (count - 1)) or 0
        local pad = (i == 1) and 2 or (3 + tailRatio * 2.2)
        local segW = cellSize - pad * 2
        local radius = (i == 1) and 8 or 7

        if i == 1 then
            headCenterX = x + cellSize * 0.5
            headCenterY = y + cellSize * 0.5

            -- Hayalet veya güçlendirici aktifken baş çevresinde yumuşak hale
            if ghostActive then
                love.graphics.setColor(headColor[1], headColor[2], headColor[3], 0.25 * alphaMult)
                love.graphics.circle("fill", headCenterX, headCenterY, cellSize * 0.56)
            end
            love.graphics.setColor(headColor[1], headColor[2], headColor[3], alphaMult)
        else
            local shade = 1.0 - tailRatio * 0.22
            love.graphics.setColor(
                bodyColor[1] * shade,
                bodyColor[2] * shade,
                bodyColor[3] * shade,
                alphaMult * (ghostActive and 0.85 or 1.0)
            )
        end

        love.graphics.rectangle("fill", x + pad, y + pad, segW, segW, radius, radius)

        -- Slow veya 2x aktifken ince kenar vurgusu
        if i == 1 and (doubleActive or slowActive) and not ghostActive then
            local accent = doubleActive and Config.COLORS.POWERUP_DOUBLE or Config.COLORS.POWERUP_SLOW
            love.graphics.setColor(accent[1], accent[2], accent[3], 0.9)
            love.graphics.setLineWidth(2)
            love.graphics.rectangle("line", x + pad, y + pad, segW, segW, radius, radius)
        end
    end

    if headCenterX and headCenterY then
        local nearFood = isNearFood(snake:getHead(), opts.food, opts.bonusItem)
        drawEyesAndTongue(headCenterX, headCenterY, cellSize, snake.direction, nearFood, elapsedTime, math.min(1, alphaMult + 0.25))
    end
end

return SnakeRenderer
