-- Faz 4: Harita / Engel Yükleyici ve Doğrulayıcı (Saf Lua — LÖVE bağımsız)
-- Referans: docs/gdd.md §6.2 (Güvenlik koridoru + tek bağlı bileşen kuralı)

local Config = require("src.config")

local Levels = {}

local LEVEL_REGISTRY = {
    open = require("assets.levels.open"),
    box = require("assets.levels.box"),
    corridors = require("assets.levels.corridors"),
    cross = require("assets.levels.cross"),
}

local DEFAULT_PORTALS = {
    open = { { col = 3, row = 5 }, { col = 13, row = 17 } },
    box = { { col = 8, row = 4 }, { col = 8, row = 18 } },
    corridors = { { col = 4, row = 3 }, { col = 12, row = 19 } },
    cross = { { col = 3, row = 4 }, { col = 13, row = 18 } },
}

function Levels.getPortalPair(mapId)
    local pair = DEFAULT_PORTALS[mapId] or DEFAULT_PORTALS.open
    return { col = pair[1].col, row = pair[1].row }, { col = pair[2].col, row = pair[2].row }
end

function Levels.getCampaignLevel(levelNum)
    local levels = Config.CAMPAIGN.LEVELS
    local idx = math.max(1, math.min(#levels, math.floor(levelNum or 1)))
    return levels[idx]
end

function Levels.getCampaignCount()
    return #Config.CAMPAIGN.LEVELS
end

function Levels.exists(mapId)
    return type(mapId) == "string" and LEVEL_REGISTRY[mapId] ~= nil
end

function Levels.get(mapId)
    if type(mapId) == "string" and LEVEL_REGISTRY[mapId] then
        return LEVEL_REGISTRY[mapId]
    end
    return LEVEL_REGISTRY.open
end

function Levels.getNextMapId(currentMapId)
    local maps = Config.MAPS
    for i = 1, #maps do
        if maps[i] == currentMapId then
            return maps[(i % #maps) + 1]
        end
    end
    return maps[1]
end

function Levels.apply(board, mapId)
    local level = Levels.get(mapId)
    if not level or not level.obstacles then
        return 0
    end

    local placed = 0
    for _, pos in ipairs(level.obstacles) do
        if board:isInBounds(pos.col, pos.row) then
            board:setObstacle(pos.col, pos.row, true)
            placed = placed + 1
        end
    end
    return placed
end

-- Haritanın GDD kurallarına uygunluğunu doğrular:
-- 1. Tüm engeller sınır içinde olmalı
-- 2. Başlangıç güvenlik koridoru (6..11, 11) engelsiz olmalı
-- 3. Tüm engelsiz hücreler BFS ile tek bir bağlı bileşen oluşturmalı (kapalı kutu yok)
function Levels.validate(mapId, cols, rows)
    if not Levels.exists(mapId) then
        return false, "unknown map: " .. tostring(mapId)
    end

    cols = cols or Config.GRID.COLS
    rows = rows or Config.GRID.ROWS
    local level = LEVEL_REGISTRY[mapId]

    local blocked = {}
    for row = 1, rows do
        blocked[row] = {}
    end

    for _, pos in ipairs(level.obstacles or {}) do
        if pos.col < 1 or pos.col > cols or pos.row < 1 or pos.row > rows then
            return false, string.format("obstacle out of bounds: (%d, %d)", pos.col, pos.row)
        end
        if pos.row == Config.SNAKE.SAFE_CORRIDOR_ROW
            and pos.col >= Config.SNAKE.SAFE_CORRIDOR_MIN_COL
            and pos.col <= Config.SNAKE.SAFE_CORRIDOR_MAX_COL
        then
            return false, string.format("obstacle blocks safe corridor at (%d, %d)", pos.col, pos.row)
        end
        blocked[pos.row][pos.col] = true
    end

    local totalOpen = 0
    local startCol, startRow = nil, nil
    for row = 1, rows do
        for col = 1, cols do
            if not blocked[row][col] then
                totalOpen = totalOpen + 1
                if not startCol then
                    startCol, startRow = col, row
                end
            end
        end
    end

    if totalOpen == 0 then
        return false, "no open cells"
    end

    local visited = {}
    for row = 1, rows do
        visited[row] = {}
    end

    local queueCol = { startCol }
    local queueRow = { startRow }
    local head = 1
    local tail = 1
    visited[startRow][startCol] = true
    local visitedCount = 1

    local DIRS = {
        { 1, 0 },
        { -1, 0 },
        { 0, 1 },
        { 0, -1 },
    }

    while head <= tail do
        local c = queueCol[head]
        local r = queueRow[head]
        head = head + 1

        for i = 1, 4 do
            local nc = c + DIRS[i][1]
            local nr = r + DIRS[i][2]
            if nc >= 1 and nc <= cols and nr >= 1 and nr <= rows then
                if not blocked[nr][nc] and not visited[nr][nc] then
                    visited[nr][nc] = true
                    visitedCount = visitedCount + 1
                    tail = tail + 1
                    queueCol[tail] = nc
                    queueRow[tail] = nr
                end
            end
        end
    end

    if visitedCount ~= totalOpen then
        return false, string.format("disconnected open cells: reachable %d / %d", visitedCount, totalOpen)
    end

    return true, nil
end

return Levels
