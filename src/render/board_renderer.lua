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
    reverse_fruit = Config.COLORS.FRUIT_REVERSE,
    frenzy_fruit = Config.COLORS.FRUIT_FRENZY,
    poison_fruit = Config.COLORS.FRUIT_POISON,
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
    elseif item.id == "reverse_fruit" then
        -- Tersine Meyve: çift yönlü ters oklar (Baş <-> Kuyruk)
        love.graphics.setColor(c[1], c[2], c[3], alpha)
        love.graphics.circle("fill", cx, cy, r * 0.88)
        love.graphics.setColor(0.04, 0.12, 0.14, alpha)
        love.graphics.setLineWidth(2.2)
        love.graphics.line(cx - 6, cy - 3, cx + 5, cy - 3)
        love.graphics.line(cx + 2, cy - 6, cx + 6, cy - 3, cx + 2, cy)
        love.graphics.line(cx + 6, cy + 3, cx - 5, cy + 3)
        love.graphics.line(cx - 2, cy, cx - 6, cy + 3, cx - 2, cy + 6)
    elseif item.id == "frenzy_fruit" then
        -- Çılgın Meyve: 3 parlak meyve çekirdeği
        love.graphics.setColor(c[1], c[2], c[3], alpha)
        love.graphics.circle("fill", cx, cy - 4, r * 0.45)
        love.graphics.circle("fill", cx - 4.5, cy + 3.5, r * 0.42)
        love.graphics.circle("fill", cx + 4.5, cy + 3.5, r * 0.42)
        love.graphics.setColor(1, 0.95, 0.8, alpha)
        love.graphics.circle("fill", cx, cy - 5, 2)
    elseif item.id == "poison_fruit" then
        -- Zehirli Meyve: mor toksik küre + X işareti
        love.graphics.setColor(c[1], c[2], c[3], alpha)
        love.graphics.circle("fill", cx, cy, r * 0.88)
        love.graphics.setColor(0.98, 0.90, 1.0, alpha)
        love.graphics.setLineWidth(2.0)
        love.graphics.line(cx - 4, cy - 4, cx + 4, cy + 4)
        love.graphics.line(cx + 4, cy - 4, cx - 4, cy + 4)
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

-- Dinamik harita öğeleri, ekstra yemler, AI rakip yılanlar ve Mecha Serpent Boss çizimi
function BoardRenderer:drawDynamicLayer(sim, elapsedTime, fonts)
    if not (sim and love and love.graphics) then
        return
    end
    local layout = Config.LAYOUT.BOARD
    local cellSize = Config.GRID.CELL_SIZE
    local t = elapsedTime or 0
    local dm = sim.dynamicMap

    if dm then
        -- 1. Kaygan Buz Zeminleri
        local ic = Config.COLORS.TILE_ICE
        for _, pos in pairs(dm.iceTiles) do
            local x = layout.x + (pos.col - 1) * cellSize
            local y = layout.y + (pos.row - 1) * cellSize
            love.graphics.setColor(ic[1], ic[2], ic[3], 0.22)
            love.graphics.rectangle("fill", x + 1, y + 1, cellSize - 2, cellSize - 2, 4, 4)
            love.graphics.setColor(0.85, 0.97, 1.0, 0.45)
            love.graphics.line(x + 6, y + 8, x + 14, y + 16)
            love.graphics.line(x + 16, y + 6, x + 26, y + 16)
        end

        -- 2. Hız Bantları (>> animasyonlu)
        local sc = Config.COLORS.TILE_SPEED
        local shift = ((t * 28) % 10) - 5
        for _, pos in pairs(dm.speedPads) do
            local x = layout.x + (pos.col - 1) * cellSize
            local y = layout.y + (pos.row - 1) * cellSize
            local cx = x + cellSize * 0.5
            local cy = y + cellSize * 0.5
            love.graphics.setColor(sc[1], sc[2], sc[3], 0.20)
            love.graphics.rectangle("fill", x + 2, y + 2, cellSize - 4, cellSize - 4, 6, 6)
            love.graphics.setColor(sc[1], sc[2], sc[3], 0.92)
            love.graphics.setLineWidth(2.2)
            love.graphics.line(cx - 7 + shift * 0.4, cy - 6, cx - 1 + shift * 0.4, cy, cx - 7 + shift * 0.4, cy + 6)
            love.graphics.line(cx + 1 + shift * 0.4, cy - 6, cx + 7 + shift * 0.4, cy, cx + 1 + shift * 0.4, cy + 6)
        end

        -- 3. Kırılabilir Bloklar (çatlak desenli kehribar blok)
        local bc = Config.COLORS.TILE_BREAKABLE
        for _, pos in pairs(dm.breakables) do
            local x = layout.x + (pos.col - 1) * cellSize
            local y = layout.y + (pos.row - 1) * cellSize
            love.graphics.setColor(bc[1], bc[2], bc[3], 0.92)
            love.graphics.rectangle("fill", x + 2, y + 2, cellSize - 4, cellSize - 4, 5, 5)
            love.graphics.setColor(1.0, 0.85, 0.55, 0.55)
            love.graphics.setLineWidth(1.6)
            love.graphics.line(x + 7, y + 6, x + 16, y + 15, x + 12, y + 25)
            love.graphics.line(x + 16, y + 15, x + 25, y + 12)
        end

        -- 4. Lazer Kapıları
        for _, laser in ipairs(dm.lasers) do
            if laser.state == "warn" or laser.state == "active" then
                local isFire = (laser.state == "active")
                local lc = isFire and Config.COLORS.LASER_BEAM or Config.COLORS.LASER_WARN
                local pulse = isFire and (0.85 + 0.15 * math.sin(t * 30)) or ((math.sin(t * 22) >= 0) and 0.85 or 0.25)
                for _, c in ipairs(laser.cells) do
                    local x = layout.x + (c.col - 1) * cellSize
                    local y = layout.y + (c.row - 1) * cellSize
                    love.graphics.setColor(lc[1], lc[2], lc[3], (isFire and 0.40 or 0.20) * pulse)
                    love.graphics.rectangle("fill", x, y, cellSize, cellSize)
                    love.graphics.setColor(lc[1], lc[2], lc[3], pulse)
                    love.graphics.rectangle("fill", x, y + cellSize * 0.38, cellSize, cellSize * 0.24)
                    if isFire then
                        love.graphics.setColor(1, 0.92, 0.95, 0.95)
                        love.graphics.rectangle("fill", x, y + cellSize * 0.45, cellSize, cellSize * 0.10)
                    end
                end
            end
        end

        -- 5. Daralan Fırtına Alanı (Storm Zone)
        if dm.stormEnabled and (dm.stormLevel > 0 or dm.stormWarning) then
            local stc = Config.COLORS.STORM_ZONE
            for row = 1, dm.rows do
                for col = 1, dm.cols do
                    if dm:isInStorm(col, row) then
                        local x = layout.x + (col - 1) * cellSize
                        local y = layout.y + (row - 1) * cellSize
                        love.graphics.setColor(stc[1], stc[2], stc[3], 0.36 + 0.08 * math.sin(t * 6 + col + row))
                        love.graphics.rectangle("fill", x, y, cellSize, cellSize)
                    elseif dm:isNextStormRing(col, row) then
                        local x = layout.x + (col - 1) * cellSize
                        local y = layout.y + (row - 1) * cellSize
                        local blink = (math.sin(t * 14) >= 0) and 0.55 or 0.15
                        love.graphics.setColor(1.0, 0.35, 0.85, blink)
                        love.graphics.setLineWidth(1.2)
                        love.graphics.rectangle("line", x + 2, y + 2, cellSize - 4, cellSize - 4)
                    end
                end
            end
        end
    end

    -- 6. Ekstra Yemler (Frenzy / Patlayan Rakip)
    if sim.extraFoods then
        local fc = Config.COLORS.FRUIT_FRENZY
        for _, ef in ipairs(sim.extraFoods) do
            local cx = layout.x + (ef.col - 0.5) * cellSize
            local cy = layout.y + (ef.row - 0.5) * cellSize
            local r = cellSize * (0.28 + 0.05 * math.sin(t * 8 + ef.col))
            love.graphics.setColor(fc[1], fc[2], fc[3], 0.28)
            love.graphics.circle("fill", cx, cy, r + 4)
            love.graphics.setColor(fc[1], fc[2], fc[3], 1.0)
            love.graphics.circle("fill", cx, cy, r)
            love.graphics.setColor(1, 0.95, 0.8, 0.9)
            love.graphics.circle("fill", cx - 2, cy - 2, r * 0.3)
        end
    end

    -- 7. AI Rakip Yılanlar
    if sim.rivals then
        local rh = Config.COLORS.RIVAL_HEAD
        local rb = Config.COLORS.RIVAL_BODY
        for _, rival in ipairs(sim.rivals) do
            if rival.alive then
                for i = #rival.segments, 1, -1 do
                    local seg = rival.segments[i]
                    local cx = layout.x + (seg.col - 0.5) * cellSize
                    local cy = layout.y + (seg.row - 0.5) * cellSize
                    local isHead = (i == 1)
                    local rad = cellSize * (isHead and 0.42 or 0.35)
                    local col = isHead and rh or rb
                    love.graphics.setColor(col[1], col[2], col[3], 0.24)
                    love.graphics.circle("fill", cx, cy, rad + 4)
                    love.graphics.setColor(col[1], col[2], col[3], 0.96)
                    love.graphics.circle("fill", cx, cy, rad)
                    if isHead then
                        love.graphics.setColor(1.0, 0.95, 0.25, 1.0)
                        love.graphics.circle("fill", cx - 4, cy - 3, 2.4)
                        love.graphics.circle("fill", cx + 4, cy - 3, 2.4)
                    end
                end
            end
        end
    end

    -- 8. MECHA SERPENT BOSS + Lazer Işını + Enerji Çekirdeği + HP Bar
    if sim.boss and sim.boss.alive then
        local boss = sim.boss
        local bh = Config.COLORS.BOSS_HEAD
        local bb = Config.COLORS.BOSS_BODY

        -- Lazer uyarısı veya ateşleme sütunu
        if boss.attackState == "warn" or boss.attackState == "fire" then
            local isFire = (boss.attackState == "fire")
            local lc = isFire and Config.COLORS.LASER_BEAM or Config.COLORS.LASER_WARN
            local bx = layout.x + (boss.beamCol - 1) * cellSize
            local headY = layout.y + (boss.segments[1].row) * cellSize
            local beamH = layout.y + layout.height - headY
            local alpha = isFire and 0.85 or ((math.sin(t * 20) >= 0) and 0.45 or 0.15)
            love.graphics.setColor(lc[1], lc[2], lc[3], alpha * 0.5)
            love.graphics.rectangle("fill", bx + 2, headY, cellSize - 4, beamH)
            if isFire then
                love.graphics.setColor(1, 0.92, 0.96, 0.95)
                love.graphics.rectangle("fill", bx + cellSize * 0.35, headY, cellSize * 0.30, beamH)
            end
        end

        -- Enerji Çekirdeği (toplanınca Boss hasar alır!)
        if boss.energyCore then
            local cx = layout.x + (boss.energyCore.col - 0.5) * cellSize
            local cy = layout.y + (boss.energyCore.row - 0.5) * cellSize
            local cc = Config.COLORS.BOSS_CORE
            local pulse = 1 + 0.18 * math.sin(t * 9)
            love.graphics.setColor(cc[1], cc[2], cc[3], 0.30)
            love.graphics.circle("fill", cx, cy, cellSize * 0.48 * pulse)
            love.graphics.setColor(cc[1], cc[2], cc[3], 1.0)
            love.graphics.polygon("fill", cx, cy - 11, cx + 11, cy, cx, cy + 11, cx - 11, cy)
            love.graphics.setColor(1, 1, 1, 0.95)
            love.graphics.circle("fill", cx, cy, 4)
        end

        -- Boss gövdesi
        local flash = boss.hitFlashTimer > 0
        for i = #boss.segments, 1, -1 do
            local seg = boss.segments[i]
            local x = layout.x + (seg.col - 1) * cellSize
            local y = layout.y + (seg.row - 1) * cellSize
            local isHead = (i == 1)
            local col = flash and { 1, 1, 1, 1 } or (isHead and bh or bb)
            love.graphics.setColor(col[1], col[2], col[3], 0.96)
            love.graphics.rectangle("fill", x + 1, y + 1, cellSize - 2, cellSize - 2, 7, 7)
            if isHead then
                love.graphics.setColor(1, 0.95, 0.2, 1)
                love.graphics.circle("fill", x + 10, y + 18, 3.5)
                love.graphics.circle("fill", x + 22, y + 18, 3.5)
            end
        end

        -- Boss HP Barı (tahtanın üst kısmında)
        local barW = 240
        local barH = 12
        local barX = layout.x + (layout.width - barW) * 0.5
        local barY = layout.y + 8
        local hpRatio = math.max(0, boss.hp / math.max(1, boss.maxHp))
        love.graphics.setColor(0.05, 0.05, 0.10, 0.85)
        love.graphics.rectangle("fill", barX - 2, barY - 2, barW + 4, barH + 4, 5, 5)
        love.graphics.setColor(Config.COLORS.BOSS_HEAD)
        love.graphics.rectangle("fill", barX, barY, barW * hpRatio, barH, 4, 4)
        if fonts then fonts:set("small") end
        love.graphics.setColor(1, 1, 1, 0.95)
        love.graphics.printf(string.format("%s  %d/%d", boss.name, boss.hp, boss.maxHp), barX, barY - 1, barW, "center")
    end
    love.graphics.setLineWidth(1)
end

return BoardRenderer
