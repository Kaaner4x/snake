-- Faz 3: Yem Üretici (Saf Lua — LÖVE bağımsız)
-- Dışarıdan enjekte edilen RNG ile boş hücre havuzundan deterministik/güvenli seçim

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

return FoodSpawner
