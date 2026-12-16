-- Faz 5: Izgara, Engeller, Standart Yem ve 5 Özel Bonus/Power-Up Çizim Katmanı
-- GPU Optimizasyonu: 315 zemin karesi + engeller tek bir SpriteBatch draw call ile çizilir.
-- Erişilebilirlik: Her power-up hem kendi rengi hem de ayırt edici geometrik simgeyle çizilir.

local Config = require("src.config")

local BoardRenderer = {}
BoardRenderer.__index = BoardRenderer

local BONUS_COLORS = {
    golden_food = Config.COLORS.FOOD_GOLDEN,
    ghost = Config.COLORS.POWERUP_GHOST,
    slow = Config.COLORS.POWERUP_SLOW,
    double_score = Config.COLORS.POWERUP_DOUBLE,
    shrink = Config.COLORS.POWERUP_SHRINK,
}

local function createTileBatch()
    if not (love and love.graphics and love.graphics.newSpriteBatch and love.image and love.image.newImageData) then
        return nil
    end
    local ok, batch = pcall(function()
        local imgData = love.image.newImageData(1, 1)
        imgData:setPixel(0, 0, 1, 1, 1, 1)
        local img = love.graphics.newImage(imgData)
        img:setFilter("nearest", "nearest")
        -- 315 zemin karesi + en fazla 315*2 engel/parlama karesi = ~945; 1024 güvenli kapasite
        return love.graphics.newSpriteBatch(img, 1024, "static")
    end)
    if ok then
        return batch
    end
    return nil
end

function BoardRenderer.new()
    return setmetatable({
        tileBatch = createTileBatch(),
        cachedBoard = nil,
        cachedObstacleCount = -1,
    }, BoardRenderer)
end

local function countObstacles(board)
    local n = 0
    if board and board.obstacles then
        for _ in pairs(board.obstacles) do
            n = n + 1
        end
    end
    return n
end

function BoardRenderer:rebuildBatch(board)
    if not self.tileBatch then
        return
    end
    local layout = Config.LAYOUT.BOARD
    local cellSize = Config.GRID.CELL_SIZE
    local batch = self.tileBatch
    batch:clear()

    local tileA = Config.COLORS.BOARD_TILE_A
    local tileB = Config.COLORS.BOARD_TILE_B
    local obsColor = Config.COLORS.OBSTACLE

    for row = 1, board.rows do
        for col = 1, board.cols do
            local x = layout.x + (col - 1) * cellSize
            local y = layout.y + (row - 1) * cellSize
            local c = (((col + row) % 2) == 0) and tileA or tileB
            batch:setColor(c[1], c[2], c[3], c[4] or 1)
            batch:add(x, y, 0, cellSize, cellSize)

            if board:hasObstacle(col, row) then
                batch:setColor(obsColor[1], obsColor[2], obsColor[3], obsColor[4] or 1)
                batch:add(x + 2, y + 2, 0, cellSize - 4, cellSize - 4)
                -- Hafif üst parlama çizgisi
                batch:setColor(1, 1, 1, 0.14)
                batch:add(x + 4, y + 3, 0, cellSize - 8, 3)
            end
        end
    end

    self.cachedBoard = board
    self.cachedObstacleCount = countObstacles(board)
end

local function drawBonusIcon(item, cx, cy, cellSize, alpha, fonts)
    local color = BONUS_COLORS[item.id] or Config.COLORS.FOOD_GOLDEN
    local r = cellSize * 0.36

    -- Yumuşak arka hale
    love.graphics.setColor(color[1], color[2], color[3], 0.22 * alpha)
    love.graphics.circle("fill", cx, cy, r + 4)

    love.graphics.setColor(color[1], color[2], color[3], alpha)

    if item.id == "golden_food" then
        -- Altın elmas + parlama noktası
        love.graphics.polygon(
            "fill",
            cx, cy - r,
            cx + r, cy,
            cx, cy + r,
            cx - r, cy
        )
        love.graphics.setColor(1, 1, 1, 0.85 * alpha)
        love.graphics.circle("fill", cx - 2, cy - 3, 2.2)
    elseif item.id == "ghost" then
        -- Hayalet silüeti (üst kubbe + alt gövde + iki küçük göz)
        love.graphics.circle("fill", cx, cy - 2, r * 0.78)
        love.graphics.rectangle("fill", cx - r * 0.78, cy - 2, r * 1.56, r * 0.92, 2, 2)
        love.graphics.setColor(0.08, 0.10, 0.14, alpha)
        love.graphics.circle("fill", cx - 3.5, cy - 3, 2)
        love.graphics.circle("fill", cx + 3.5, cy - 3, 2)
    elseif item.id == "slow" then
        -- Kum saati simgesi
        local hw = r * 0.78
        local hh = r * 0.85
        love.graphics.polygon("fill", cx - hw, cy - hh, cx + hw, cy - hh, cx, cy)
        love.graphics.polygon("fill", cx - hw, cy + hh, cx + hw, cy + hh, cx, cy)
        love.graphics.setColor(1, 1, 1, 0.65 * alpha)
        love.graphics.setLineWidth(1.5)
        love.graphics.line(cx - hw, cy - hh, cx + hw, cy - hh)
        love.graphics.line(cx - hw, cy + hh, cx + hw, cy + hh)
    elseif item.id == "double_score" then
        -- 2X rozet
        love.graphics.rectangle("fill", cx - r, cy - r * 0.82, r * 2, r * 1.64, 5, 5)
        love.graphics.setColor(0.08, 0.10, 0.14, alpha)
        if fonts then
            fonts:set("small")
        end
        local font = love.graphics.getFont()
        local fh = font and font:getHeight() or 12
        love.graphics.printf("2X", cx - r, cy - fh / 2, r * 2, "center")
    elseif item.id == "shrink" then
        -- İçe dönük makas / kısaltma okları (> <)
        local s = r * 0.75
        love.graphics.setLineWidth(2.5)
        love.graphics.line(cx - s, cy - s * 0.7, cx - 2, cy, cx - s, cy + s * 0.7)
        love.graphics.line(cx + s, cy - s * 0.7, cx + 2, cy, cx + s, cy + s * 0.7)
    else
        love.graphics.circle("fill", cx, cy, r)
    end
end

function BoardRenderer:draw(board, food, bonusItem, elapsedTime, ghostProtected, fonts)
    if not (love and love.graphics) then
        return
    end

    local layout = Config.LAYOUT.BOARD
    local cellSize = Config.GRID.CELL_SIZE
    local t = elapsedTime or 0

    if self.tileBatch then
        local obsCount = countObstacles(board)
        if self.cachedBoard ~= board or self.cachedObstacleCount ~= obsCount then
            self:rebuildBatch(board)
        end
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(self.tileBatch, 0, 0)
    else
        for row = 1, board.rows do
            for col = 1, board.cols do
                local x = layout.x + (col - 1) * cellSize
                local y = layout.y + (row - 1) * cellSize
                local isEven = ((col + row) % 2) == 0

                love.graphics.setColor(isEven and Config.COLORS.BOARD_TILE_A or Config.COLORS.BOARD_TILE_B)
                love.graphics.rectangle("fill", x, y, cellSize, cellSize)

                if board:hasObstacle(col, row) then
                    love.graphics.setColor(Config.COLORS.OBSTACLE)
                    love.graphics.rectangle("fill", x + 2, y + 2, cellSize - 4, cellSize - 4, 4, 4)
                    love.graphics.setColor(1, 1, 1, 0.12)
                    love.graphics.rectangle("fill", x + 4, y + 3, cellSize - 8, 3, 2, 2)
                end
            end
        end
    end

    -- Standart yem (nefes alan animasyon)
    if food then
        local cx = layout.x + (food.col - 0.5) * cellSize
        local cy = layout.y + (food.row - 0.5) * cellSize
        local pulse = 1 + 0.08 * math.sin(t * 6.0)
        local size = (cellSize - 10) * pulse
        local fc = Config.COLORS.FOOD_STANDARD

        love.graphics.setColor(fc[1], fc[2], fc[3], 0.24)
        love.graphics.circle("fill", cx, cy, size * 0.68)

        love.graphics.setColor(fc)
        love.graphics.rectangle("fill", cx - size / 2, cy - size / 2, size, size, 6, 6)

        love.graphics.setColor(1, 1, 1, 0.65)
        love.graphics.circle("fill", cx - size * 0.18, cy - size * 0.18, 2.2)
    end

    -- Bonus / Power-Up öğesi
    if bonusItem then
        local bx = layout.x + (bonusItem.col - 1) * cellSize
        local by = layout.y + (bonusItem.row - 1) * cellSize
        local cx = bx + cellSize * 0.5
        local cy = by + cellSize * 0.5
        local bob = math.sin(t * 5.0) * 1.5

        local alpha = 1.0
        if bonusItem.warningSec and bonusItem.remainingSec <= bonusItem.warningSec then
            alpha = (math.sin(t * 22.0) >= 0) and 1.0 or 0.28
        end

        drawBonusIcon(bonusItem, cx, cy + bob, cellSize, alpha, fonts)

        -- Hücre altında ince harita ömrü çubuğu
        if bonusItem.maxLifetimeSec and bonusItem.maxLifetimeSec > 0 then
            local ratio = math.max(0, math.min(1, bonusItem.remainingSec / bonusItem.maxLifetimeSec))
            local bc = BONUS_COLORS[bonusItem.id] or Config.COLORS.FOOD_GOLDEN
            love.graphics.setColor(0, 0, 0, 0.45)
            love.graphics.rectangle("fill", bx + 3, by + cellSize - 4, cellSize - 6, 2.5, 1, 1)
            love.graphics.setColor(bc[1], bc[2], bc[3], 0.9)
            love.graphics.rectangle("fill", bx + 3, by + cellSize - 4, (cellSize - 6) * ratio, 2.5, 1, 1)
        end
    end

    -- Izgara çerçevesi (Hayalet modunda buz mavisi vurgu)
    if ghostProtected then
        local gc = Config.COLORS.POWERUP_GHOST
        love.graphics.setColor(gc[1], gc[2], gc[3], 0.85)
        love.graphics.setLineWidth(3)
    else
        love.graphics.setColor(Config.COLORS.BOARD_BORDER)
        love.graphics.setLineWidth(2)
    end
    love.graphics.rectangle("line", layout.x, layout.y, layout.width, layout.height)
end

return BoardRenderer
