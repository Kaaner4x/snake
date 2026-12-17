-- Yapay Zeka Rakip Yılan (AI Rival Snake — Saf Lua, LÖVE bağımsız)
-- Yem arar, engellerden/duvarlardan kaçar; oyuncunun gövdesine, Dash'ine veya Shockwave'ine çarpınca patlar!

local Config = require("src.config")

local AiSnake = {}
AiSnake.__index = AiSnake

local DIRS = {
    { name = "up",    dx = 0,  dy = -1 },
    { name = "down",  dx = 0,  dy = 1  },
    { name = "left",  dx = -1, dy = 0  },
    { name = "right", dx = 1,  dy = 0  },
}

local OPPOSITE = {
    up = "down",
    down = "up",
    left = "right",
    right = "left",
}

local function copySegments(segs)
    local out = {}
    for i = 1, #segs do
        out[i] = { col = segs[i].col, row = segs[i].row }
    end
    return out
end

function AiSnake.new(opts)
    opts = opts or {}
    local startCol = opts.col or 3
    local startRow = opts.row or 3
    local dir = opts.direction or "right"
    local length = opts.length or Config.AI_RIVAL.INITIAL_LENGTH or 4

    local dx, dy = 1, 0
    for _, d in ipairs(DIRS) do
        if d.name == dir then
            dx, dy = d.dx, d.dy
            break
        end
    end

    local segments = {}
    for i = 1, length do
        local c = startCol - dx * (i - 1)
        local r = startRow - dy * (i - 1)
        segments[i] = { col = c, row = r }
    end

    return setmetatable({
        id = opts.id or 1,
        segments = segments,
        prevSegments = copySegments(segments),
        direction = dir,
        pendingGrowth = 0,
        alive = true,
    }, AiSnake)
end

function AiSnake:getHead()
    return self.segments[1]
end

function AiSnake:occupies(col, row)
    if not self.alive then
        return false
    end
    for i = 1, #self.segments do
        if self.segments[i].col == col and self.segments[i].row == row then
            return true
        end
    end
    return false
end

function AiSnake:isWithinRadius(centerCol, centerRow, radius)
    if not self.alive then
        return false
    end
    for i = 1, #self.segments do
        local dist = math.max(math.abs(self.segments[i].col - centerCol), math.abs(self.segments[i].row - centerRow))
        if dist <= radius then
            return true
        end
    end
    return false
end

function AiSnake:addGrowth(amount)
    self.pendingGrowth = self.pendingGrowth + (amount or 1)
end

function AiSnake:_isCellBlocked(col, row, board, dynamicMap)
    if not board:isInBounds(col, row) then
        return true
    end
    if board:hasObstacle(col, row) then
        return true
    end
    if dynamicMap and (dynamicMap:hasBreakable(col, row) or dynamicMap:isActiveLaser(col, row) or dynamicMap:isInStorm(col, row)) then
        return true
    end
    -- Kendi gövdesi (kuyruk ucu hariç)
    for i = 1, #self.segments - 1 do
        if self.segments[i].col == col and self.segments[i].row == row then
            return true
        end
    end
    return false
end

-- Greedy lookahead ile hedefe (yem) yönelen akıllı AI adımı
-- Dönüş: "moved", "crashed_player", "crashed_wall"
function AiSnake:step(board, dynamicMap, targetFood)
    if not self.alive then
        return "dead"
    end

    local head = self.segments[1]
    local bestDir = nil
    local bestScore = -1e9

    for _, d in ipairs(DIRS) do
        if d.name ~= OPPOSITE[self.direction] then
            local nc = head.col + d.dx
            local nr = head.row + d.dy
            if not self:_isCellBlocked(nc, nr, board, dynamicMap) then
                local score = 0
                -- Oyuncu gövdesinden kaçınmaya çalış ama sıkışırsa çarpabilir
                if board:hasSnake(nc, nr) then
                    score = score - 500
                end
                if targetFood then
                    local dist = math.abs(nc - targetFood.col) + math.abs(nr - targetFood.row)
                    score = score - dist * 10
                end
                -- Bir sonraki adımın açıklığını kontrol et (çıkmaza girmemek için)
                local openNeighbors = 0
                for _, d2 in ipairs(DIRS) do
                    if not self:_isCellBlocked(nc + d2.dx, nr + d2.dy, board, dynamicMap) then
                        openNeighbors = openNeighbors + 1
                    end
                end
                score = score + openNeighbors * 4
                if d.name == self.direction then
                    score = score + 1
                end
                if score > bestScore then
                    bestScore = score
                    bestDir = d
                end
            end
        end
    end

    if not bestDir then
        self.alive = false
        return "crashed_wall"
    end

    local nextCol = head.col + bestDir.dx
    local nextRow = head.row + bestDir.dy
    self.direction = bestDir.name

    -- Oyuncunun gövdesine çarptıysa AI yılan patlar (oyuncu onu kesti!)
    if board:hasSnake(nextCol, nextRow) then
        self.alive = false
        return "crashed_player"
    end

    self.prevSegments = copySegments(self.segments)
    table.insert(self.segments, 1, { col = nextCol, row = nextRow })
    if self.pendingGrowth > 0 then
        self.pendingGrowth = self.pendingGrowth - 1
    else
        table.remove(self.segments)
    end

    return "moved", nextCol, nextRow
end

return AiSnake
