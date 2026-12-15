-- Faz 3: Izgara Haritası ve Doluluk Yönetimi (Saf Lua — LÖVE bağımsız)
-- 1-tabanlı koordinat sistemi: col in [1..cols], row in [1..rows]

local Config = require("src.config")

local Board = {}
Board.__index = Board

Board.CELL = {
    EMPTY = "empty",
    WALL = "wall",
    SNAKE = "snake",
    FOOD = "food",
    POWERUP = "powerup",
}

function Board.new(cols, rows)
    local self = setmetatable({
        cols = cols or Config.GRID.COLS,
        rows = rows or Config.GRID.ROWS,
        grid = {},
        obstacles = {},
        snakeCounts = {},
    }, Board)
    self:clear()
    return self
end

function Board:clear()
    self.grid = {}
    self.obstacles = {}
    self.snakeCounts = {}
    for row = 1, self.rows do
        local line = {}
        local obsLine = {}
        local snakeLine = {}
        for col = 1, self.cols do
            line[col] = Board.CELL.EMPTY
            obsLine[col] = false
            snakeLine[col] = 0
        end
        self.grid[row] = line
        self.obstacles[row] = obsLine
        self.snakeCounts[row] = snakeLine
    end
end

function Board:isInBounds(col, row)
    return col >= 1 and col <= self.cols and row >= 1 and row <= self.rows
end

function Board:wrap(col, row)
    local wrapped = false
    if col < 1 then
        col = self.cols
        wrapped = true
    elseif col > self.cols then
        col = 1
        wrapped = true
    end

    if row < 1 then
        row = self.rows
        wrapped = true
    elseif row > self.rows then
        row = 1
        wrapped = true
    end

    return col, row, wrapped
end

function Board:getCell(col, row)
    if not self:isInBounds(col, row) then
        return nil
    end
    return self.grid[row][col]
end

function Board:setCell(col, row, value)
    if not self:isInBounds(col, row) then
        return false
    end
    if value == Board.CELL.WALL then
        self.obstacles[row][col] = true
    elseif value == Board.CELL.EMPTY then
        self.obstacles[row][col] = false
        self.snakeCounts[row][col] = 0
    elseif value == Board.CELL.SNAKE then
        if self.snakeCounts[row][col] < 1 then
            self.snakeCounts[row][col] = 1
        end
    end
    self.grid[row][col] = value
    return true
end

function Board:setObstacle(col, row, isObstacle)
    if not self:isInBounds(col, row) then
        return false
    end
    local enabled = isObstacle and true or false
    self.obstacles[row][col] = enabled
    if self.snakeCounts[row][col] == 0 then
        if enabled then
            self.grid[row][col] = Board.CELL.WALL
        elseif self.grid[row][col] == Board.CELL.WALL then
            self.grid[row][col] = Board.CELL.EMPTY
        end
    end
    return true
end

function Board:hasObstacle(col, row)
    if not self:isInBounds(col, row) then
        return false
    end
    return self.obstacles[row][col] == true
end

function Board:getSnakeCount(col, row)
    if not self:isInBounds(col, row) then
        return 0
    end
    return self.snakeCounts[row][col]
end

function Board:hasSnake(col, row)
    return self:getSnakeCount(col, row) > 0
end

function Board:addSnakeSegment(col, row)
    if not self:isInBounds(col, row) then
        return false
    end
    self.snakeCounts[row][col] = self.snakeCounts[row][col] + 1
    self.grid[row][col] = Board.CELL.SNAKE
    return true
end

function Board:removeSnakeSegment(col, row)
    if not self:isInBounds(col, row) then
        return false
    end
    local nextCount = self.snakeCounts[row][col] - 1
    if nextCount < 0 then
        nextCount = 0
    end
    self.snakeCounts[row][col] = nextCount

    if nextCount > 0 then
        self.grid[row][col] = Board.CELL.SNAKE
    elseif self.obstacles[row][col] then
        self.grid[row][col] = Board.CELL.WALL
    elseif self.grid[row][col] == Board.CELL.SNAKE then
        self.grid[row][col] = Board.CELL.EMPTY
    end
    return true
end

function Board:getFreeCells()
    local free = {}
    for row = 1, self.rows do
        local line = self.grid[row]
        for col = 1, self.cols do
            if line[col] == Board.CELL.EMPTY then
                free[#free + 1] = { col = col, row = row }
            end
        end
    end
    return free
end

function Board:countFreeCells()
    local count = 0
    for row = 1, self.rows do
        local line = self.grid[row]
        for col = 1, self.cols do
            if line[col] == Board.CELL.EMPTY then
                count = count + 1
            end
        end
    end
    return count
end

return Board
