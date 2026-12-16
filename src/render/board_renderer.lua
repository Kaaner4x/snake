-- Modern Izgara, Engeller, Işınlanma Portalları, Canlı Yemler ve 7 Özel Power-Up Çizim Katmanı
-- GPU Optimizasyonu: Zemin kareleri + engeller tek bir SpriteBatch draw call ile çizilir.

local Config = require("src.config")

local BoardRenderer = {}
BoardRenderer.__index = BoardRenderer

local BONUS_COLORS = {
    golden_food = Config.COLORS.FOOD_GOLDEN,
    ghost = Config.COLORS.POWERUP_GHOST,
    slow = Config.COLORS.POWERUP_SLOW,
    magnet = Config.COLORS.POWERUP_MAGNET,
    shield = Config.COLORS.POWERUP_SHIELD,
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
        return love.graphics.newSpriteBatch(img, 1400, "static")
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
        cachedObstacleSig = -1,
    }, BoardRenderer)
end

local function computeObstacleSig(board)
    local sig = 0
    if board and board.obstacles then
        for r = 1, board.rows do
            local row = board.obstacles[r]
            if row then
                for c = 1, board.cols do
                    if row[c] then
                        sig = sig + r * 31 + c
                    end
                end
            end
        end
    end
    return sig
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
                -- Gölge tabanı
                batch:setColor(0.03, 0.04, 0.07, 0.65)
                batch:add(x + 2, y + 4, 0, cellSize - 4, cellSize - 4)
                -- Ana metalik blok
                batch:setColor(obsColor[1], obsColor[2], obsColor[3], 1.0)
                batch:add(x + 2, y + 2, 0, cellSize - 4, cellSize - 4)
                -- Üst neon eğim parlaması
                batch:setColor(0.75, 0.88, 1.0, 0.24)
                batch:add(x + 4, y + 3, 0, cellSize - 8, 3)
                -- Alt koyu eğim
                batch:setColor(0.05, 0.08, 0.14, 0.45)
                batch:add(x + 4, y + cellSize - 6, 0, cellSize - 8, 3)
            end
        end
    end

    self.cachedBoard = board
    self.cachedObstacleSig = computeObstacleSig(board)
end

local function drawPortal(portal, layout, cellSize, t)
    local cx = layout.x + (portal.col - 0.5) * cellSize
    local cy = layout.y + (portal.row - 0.5) * cellSize
    local color = (portal.id == "A") and Config.COLORS.PORTAL_A or Config.COLORS.PORTAL_B
    local pulse = 1.0 + 0.10 * math.sin(t * 5.0 + (portal.id == "A" and 0 or math.pi))
    local r = cellSize * 0.44 * pulse

    -- Dış neon hale
    love.graphics.setColor(color[1], color[2], color[3], 0.22)
    love.graphics.circle("fill", cx, cy, r + 5)

    -- Koyu girdap merkezi
    love.graphics.setColor(0.04, 0.05, 0.10, 0.92)
    love.graphics.circle("fill", cx, cy, r * 0.72)

    -- Dönen dış halka yayları
    local spin = t * 3.8 * (portal.id == "A" and 1 or -1)
    love.graphics.setColor(color[1], color[2], color[3], 0.95)
    love.graphics.setLineWidth(2.6)
    love.graphics.arc("line", "open", cx, cy, r, spin, spin + math.pi * 1.35)
    love.graphics.setColor(1, 1, 1, 0.85)
    love.graphics.setLineWidth(1.6)
    love.graphics.arc("line", "open", cx, cy, r * 0.65, -spin * 1.4, -spin * 1.4 + math.pi * 1.1)

    -- Yörüngede dönen 2 enerji parçacığı
    for i = 0, 1 do
        local ang = spin * 1.2 + i * math.pi
        local ox = cx + math.cos(ang) * r
        local oy = cy + math.sin(ang) * r
        love.graphics.setColor(1, 1, 1, 0.92)
        love.graphics.circle("fill", ox, oy, 2.2)
    end
end

local function drawBonusIcon(item, cx, cy, cellSize, alpha, t, fonts)
    local color = BONUS_COLORS[item.id] or Config.COLORS.FOOD_GOLDEN
    local pulse = 1.0 + 0.08 * math.sin(t * 7.0)
    local r = cellSize * 0.36 * pulse

    -- Çok katmanlı neon hale
    love.graphics.setColor(color[1], color[2], color[3], 0.16 * alpha)
    love.graphics.circle("fill", cx, cy, r + 7)
    love.graphics.setColor(color[1], color[2], color[3], 0.30 * alpha)
    love.graphics.circle("fill", cx, cy, r + 3)

    love.graphics.setColor(color[1], color[2], color[3], alpha)

    if item.id == "golden_food" then
        -- Dönen altın elmas + parlama noktası
        love.graphics.polygon("fill", cx, cy - r, cx + r, cy, cx, cy + r, cx - r, cy)
        love.graphics.setColor(1, 1, 1, 0.9 * alpha)
        love.graphics.polygon("fill", cx, cy - r * 0.5, cx + r * 0.45, cy, cx, cy + r * 0.5, cx - r * 0.45, cy)
    elseif item.id == "ghost" then
        -- Hayalet silüeti
        love.graphics.circle("fill", cx, cy - 2, r * 0.78)
        love.graphics.rectangle("fill", cx - r * 0.78, cy - 2, r * 1.56, r * 0.92, 2, 2)
        love.graphics.setColor(0.06, 0.08, 0.12, alpha)
        love.graphics.circle("fill", cx - 3.5, cy - 3, 2)
        love.graphics.circle("fill", cx + 3.5, cy - 3, 2)
    elseif item.id == "slow" then
        -- Kum saati simgesi
        local hw = r * 0.78
        local hh = r * 0.85
        love.graphics.polygon("fill", cx - hw, cy - hh, cx + hw, cy - hh, cx, cy)
        love.graphics.polygon("fill", cx - hw, cy + hh, cx + hw, cy + hh, cx, cy)
        love.graphics.setColor(1, 1, 1, 0.72 * alpha)
        love.graphics.setLineWidth(1.6)
        love.graphics.line(cx - hw, cy - hh, cx + hw, cy - hh)
        love.graphics.line(cx - hw, cy + hh, cx + hw, cy + hh)
    elseif item.id == "magnet" then
        -- U-şekilli neon mıknatıs
        love.graphics.setLineWidth(3.4)
        love.graphics.arc("line", "open", cx, cy - 1, r * 0.68, 0, math.pi)
        love.graphics.line(cx - r * 0.68, cy - 1, cx - r * 0.68, cy - r * 0.72)
        love.graphics.line(cx + r * 0.68, cy - 1, cx + r * 0.68, cy - r * 0.72)
        -- Parlak gümüş kutup uçları
        love.graphics.setColor(0.95, 0.98, 1.0, alpha)
        love.graphics.rectangle("fill", cx - r * 0.68 - 2.5, cy - r * 0.85, 5, 4, 1, 1)
        love.graphics.rectangle("fill", cx + r * 0.68 - 2.5, cy - r * 0.85, 5, 4, 1, 1)
    elseif item.id == "shield" then
        -- Altıgen enerji kalkanı
        love.graphics.polygon(
            "fill",
            cx, cy - r * 0.95,
            cx + r * 0.82, cy - r * 0.42,
            cx + r * 0.70, cy + r * 0.45,
            cx, cy + r * 0.98,
            cx - r * 0.70, cy + r * 0.45,
            cx - r * 0.82, cy - r * 0.42
        )
        love.graphics.setColor(1, 1, 1, 0.80 * alpha)
        love.graphics.setLineWidth(1.6)
        love.graphics.polygon(
            "line",
            cx, cy - r * 0.65,
            cx + r * 0.52, cy - r * 0.28,
            cx + r * 0.44, cy + r * 0.30,
            cx, cy + r * 0.65,
            cx - r * 0.44, cy + r * 0.30,
            cx - r * 0.52, cy - r * 0.28
        )
    elseif item.id == "double_score" then
        -- 2X rozet
        love.graphics.rectangle("fill", cx - r, cy - r * 0.82, r * 2, r * 1.64, 5, 5)
        love.graphics.setColor(0.06, 0.08, 0.12, alpha)
        if fonts then fonts:set("small") end
        local font = love.graphics.getFont()
        local fh = font and font:getHeight() or 12
        love.graphics.printf("2X", cx - r, cy - fh / 2, r * 2, "center")
    elseif item.id == "shrink" then
        local s = r * 0.75
        love.graphics.setLineWidth(2.6)
        love.graphics.line(cx - s, cy - s * 0.7, cx - 2, cy, cx - s, cy + s * 0.7)
        love.graphics.line(cx + s, cy - s * 0.7, cx + 2, cy, cx + s, cy + s * 0.7)
    else
        love.graphics.circle("fill", cx, cy, r)
    end
end

function BoardRenderer:draw(board, food, bonusItem, elapsedTime, borderState, fonts)
    if not (love and love.graphics) then
        return
    end

    local layout = Config.LAYOUT.BOARD
    local cellSize = Config.GRID.CELL_SIZE
    local t = elapsedTime or 0

    -- Dış derin gölge
    love.graphics.setColor(0, 0, 0, 0.45)
    love.graphics.rectangle("fill", layout.x - 3, layout.y - 3, layout.width + 6, layout.height + 6, 6, 6)

    if self.tileBatch then
        local obsSig = computeObstacleSig(board)
        if self.cachedBoard ~= board or self.cachedObstacleSig ~= obsSig then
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
                    love.graphics.setColor(0.75, 0.88, 1.0, 0.20)
                    love.graphics.rectangle("fill", x + 4, y + 3, cellSize - 8, 3, 2, 2)
                end
            end
        end
    end

    -- Işınlanma Portalları (A & B)
    local portals = board.getPortals and board:getPortals() or nil
    if portals then
        for i = 1, #portals do
            drawPortal(portals[i], layout, cellSize, t)
        end
    end

    -- Standart yem (nabız gibi büyüyüp küçülen canlı neon yem + yörünge halkası)
    if food then
        local cx = layout.x + (food.col - 0.5) * cellSize
        local cy = layout.y + (food.row - 0.5) * cellSize
        local pulse = 1 + 0.13 * math.sin(t * 6.5)
        local r = (cellSize * 0.34) * pulse
        local fc = Config.COLORS.FOOD_STANDARD

        -- Dış nabız halkası
        local ringPhase = (t * 1.4) % 1.0
        love.graphics.setColor(fc[1], fc[2], fc[3], (1 - ringPhase) * 0.42)
        love.graphics.setLineWidth(1.6)
        love.graphics.circle("line", cx, cy, r + ringPhase * 9)

        -- Yumuşak neon parıltı
        love.graphics.setColor(fc[1], fc[2], fc[3], 0.25)
        love.graphics.circle("fill", cx, cy, r + 5)

        -- Ana küre
        love.graphics.setColor(fc[1], fc[2], fc[3], 1.0)
        love.graphics.circle("fill", cx, cy, r)

        -- Parlak üst vurgu
        love.graphics.setColor(1, 0.85, 0.9, 0.85)
        love.graphics.circle("fill", cx - r * 0.32, cy - r * 0.32, r * 0.28)
    end

    -- Bonus / Power-Up öğesi
    if bonusItem then
        local bx = layout.x + (bonusItem.col - 1) * cellSize
        local by = layout.y + (bonusItem.row - 1) * cellSize
        local cx = bx + cellSize * 0.5
        local cy = by + cellSize * 0.5
        local bob = math.sin(t * 5.2) * 2.0

        local alpha = 1.0
        if bonusItem.warningSec and bonusItem.remainingSec <= bonusItem.warningSec then
            alpha = (math.sin(t * 22.0) >= 0) and 1.0 or 0.28
        end

        drawBonusIcon(bonusItem, cx, cy + bob, cellSize, alpha, t, fonts)

        -- Hücre altında ince harita ömrü çubuğu
        if bonusItem.maxLifetimeSec and bonusItem.maxLifetimeSec > 0 then
            local ratio = math.max(0, math.min(1, bonusItem.remainingSec / bonusItem.maxLifetimeSec))
            local bc = BONUS_COLORS[bonusItem.id] or Config.COLORS.FOOD_GOLDEN
            love.graphics.setColor(0, 0, 0, 0.5)
            love.graphics.rectangle("fill", bx + 3, by + cellSize - 4, cellSize - 6, 2.5, 1, 1)
            love.graphics.setColor(bc[1], bc[2], bc[3], 0.95)
            love.graphics.rectangle("fill", bx + 3, by + cellSize - 4, (cellSize - 6) * ratio, 2.5, 1, 1)
        end
    end

    -- Dinamik neon ızgara çerçevesi
    local borderColor = Config.COLORS.BOARD_BORDER
    local borderWidth = 2
    local glowAlpha = 0.14

    if type(borderState) == "boolean" then
        if borderState then
            borderColor = Config.COLORS.POWERUP_GHOST
            borderWidth = 3
            glowAlpha = 0.30
        end
    elseif type(borderState) == "table" then
        if borderState.color then
            borderColor = borderState.color
            borderWidth = borderState.width or 2.8
            glowAlpha = borderState.glowAlpha or 0.26
        end
    end

    love.graphics.setColor(borderColor[1], borderColor[2], borderColor[3], glowAlpha)
    love.graphics.setLineWidth(borderWidth + 4)
    love.graphics.rectangle("line", layout.x - 1, layout.y - 1, layout.width + 2, layout.height + 2, 4, 4)

    love.graphics.setColor(borderColor[1], borderColor[2], borderColor[3], 0.92)
    love.graphics.setLineWidth(borderWidth)
    love.graphics.rectangle("line", layout.x, layout.y, layout.width, layout.height, 3, 3)
end

return BoardRenderer
