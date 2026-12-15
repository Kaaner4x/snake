-- Faz 3: Yılan Çizim Katmanı (SnakeRenderer)
-- Fixed Timestep alpha değeri ile yumuşak enterpolasyon (lerp) uygular.

local Config = require("src.config")

local SnakeRenderer = {}
SnakeRenderer.__index = SnakeRenderer

local function lerp(a, b, t)
    return a + (b - a) * t
end

function SnakeRenderer.new()
    return setmetatable({}, SnakeRenderer)
end

function SnakeRenderer:draw(snake, alpha)
    local layout = Config.LAYOUT.BOARD
    local cellSize = Config.GRID.CELL_SIZE
    local segments = snake.segments
    local prevSegments = snake.prevSegments
    local t = snake.wrappedLastTick and 1 or (alpha or 1)

    for i = #segments, 1, -1 do
        local curr = segments[i]
        local prev = prevSegments[i] or curr

        -- Wrap-around veya 1 hücreden büyük sıçramalarda enterpolasyonu atla
        local useLerp = (math.abs(curr.col - prev.col) + math.abs(curr.row - prev.row)) <= 1
        local drawCol = useLerp and lerp(prev.col, curr.col, t) or curr.col
        local drawRow = useLerp and lerp(prev.row, curr.row, t) or curr.row

        local x = layout.x + (drawCol - 1) * cellSize
        local y = layout.y + (drawRow - 1) * cellSize
        local pad = (i == 1) and 2 or 3

        love.graphics.setColor(i == 1 and Config.COLORS.SNAKE_HEAD or Config.COLORS.SNAKE_BODY)
        love.graphics.rectangle("fill", x + pad, y + pad, cellSize - pad * 2, cellSize - pad * 2, 6, 6)
    end
end

return SnakeRenderer
