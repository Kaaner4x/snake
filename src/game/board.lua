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
    PORTAL = "portal",
}

function Board.new(cols, rows)
    local self = setmetatable({
        cols = cols or Config.GRID.COLS,
        rows = rows or Config.GRID.ROWS,
        grid = {},
        obstacles = {},
        snakeCounts = {},
        portals = nil,
    }, Board)
    self:clear()
    return self
end

function Board:clear()
    self.grid = {}
    self.obstacles = {}
    self.snakeCounts = {}
    self.portals = nil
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
    elseif self:isPortal(col, row) then
        self.grid[row][col] = Board.CELL.PORTAL
    elseif self.grid[row][col] == Board.CELL.SNAKE then
        self.grid[row][col] = Board.CELL.EMPTY
    end
    return true
end

function Board:clearPortals()
    if not self.portals then
        return
    end
    for _, p in ipairs(self.portals) do
        if self:isInBounds(p.col, p.row) and self.grid[p.row][p.col] == Board.CELL.PORTAL then
            self.grid[p.row][p.col] = Board.CELL.EMPTY
        end
    end
    self.portals = nil
end

function Board:setPortals(p1, p2)
    self:clearPortals()
    if not p1 or not p2 then
        return false
    end
    if not (self:isInBounds(p1.col, p1.row) and self:isInBounds(p2.col, p2.row)) then
        return false
    end
    if p1.col == p2.col and p1.row == p2.row then
        return false
    end
    if self:hasObstacle(p1.col, p1.row) or self:hasObstacle(p2.col, p2.row) then
        return false
    end
    if self:hasSnake(p1.col, p1.row) or self:hasSnake(p2.col, p2.row) then
        return false
    end

    self.portals = {
        { col = p1.col, row = p1.row, id = "A" },
        { col = p2.col, row = p2.row, id = "B" },
    }
    self.grid[p1.row][p1.col] = Board.CELL.PORTAL
    self.grid[p2.row][p2.col] = Board.CELL.PORTAL
    return true
end

function Board:getPortals()
    return self.portals
end

function Board:isPortal(col, row)
    if not self.portals then
        return false
    end
    local a, b = self.portals[1], self.portals[2]
    return (a.col == col and a.row == row) or (b.col == col and b.row == row)
end

function Board:getPortalDestination(col, row)
    if not self.portals then
        return nil, nil
    end
    local a, b = self.portals[1], self.portals[2]
    if a.col == col and a.row == row then
        return b.col, b.row, "A"
    elseif b.col == col and b.row == row then
        return a.col, a.row, "B"
    end
    return nil, nil, nil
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
