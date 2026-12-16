-- Faz 4: Yem ve Bonus/Power-Up Üretici (Saf Lua — LÖVE bağımsız)
-- Dışarıdan enjekte edilen RNG ile boş hücre havuzundan deterministik/güvenli seçim

local Config = require("src.config")
local Board = require("src.game.board")

local FoodSpawner = {}
FoodSpawner.__index = FoodSpawner

function FoodSpawner.new(rng)
    return setmetatable({
        rng = rng or math.random,
    }, FoodSpawner)
end

function FoodSpawner:spawnStandard(board)
    local freeCells = board:getFreeCells()
    local count = #freeCells
    if count == 0 then
        return nil
    end

    local index = self.rng(1, count)
    local cell = freeCells[index]
    board:setCell(cell.col, cell.row, Board.CELL.FOOD)
    return {
        col = cell.col,
        row = cell.row,
        kind = "standard",
    }
end

function FoodSpawner:pickBonusId(snakeLength)
    snakeLength = snakeLength or Config.SNAKE.INITIAL_LENGTH
    local eligible = {}
    local totalWeight = 0

    for _, id in ipairs(Config.POWERUPS.ITEM_ORDER) do
        local def = Config.POWERUPS.ITEMS[id]
        if def and def.spawnWeight and def.spawnWeight > 0 then
            local minLen = def.minSnakeLengthToSpawn or 0
            if snakeLength >= minLen then
                totalWeight = totalWeight + def.spawnWeight
                eligible[#eligible + 1] = { id = id, cumulative = totalWeight }
            end
        end
    end

    if totalWeight <= 0 then
        return nil
    end

    local roll = self.rng(1, totalWeight)
    for _, entry in ipairs(eligible) do
        if roll <= entry.cumulative then
            return entry.id
        end
    end
    return eligible[#eligible].id
end

function FoodSpawner:spawnBonus(board, snakeLength, forcedId)
    local freeCells = board:getFreeCells()
    local count = #freeCells
    if count == 0 then
        return nil
    end

    local id = forcedId or self:pickBonusId(snakeLength)
    local def = id and Config.POWERUPS.ITEMS[id]
    if not def then
        return nil
    end

    local index = self.rng(1, count)
    local cell = freeCells[index]
    board:setCell(cell.col, cell.row, Board.CELL.POWERUP)

    local lifetime = def.boardLifetimeSec or Config.POWERUPS.DEFAULT_BOARD_LIFETIME_SEC
    return {
        col = cell.col,
        row = cell.row,
        id = id,
        kind = def.kind,
        remainingSec = lifetime,
        maxLifetimeSec = lifetime,
        warningSec = def.warningSec or Config.POWERUPS.DEFAULT_WARNING_SEC,
    }
end

return FoodSpawner
