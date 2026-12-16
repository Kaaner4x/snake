-- Faz 3: Yılan Durumu ve 2 Elemanlı Girdi Kuyruğu (Saf Lua — LÖVE bağımsız)
-- 180° kendi içine dönme hatasını engelleyen Input Queue tasarımı

local Config = require("src.config")

local Snake = {}
Snake.__index = Snake

local DIRECTION_DELTAS = {
    up    = { dx = 0,  dy = -1 },
    down  = { dx = 0,  dy = 1  },
    left  = { dx = -1, dy = 0  },
    right = { dx = 1,  dy = 0  },
}

local OPPOSITE_DIRECTION = {
    up = "down",
    down = "up",
    left = "right",
    right = "left",
}

local function copySegments(segments)
    local copy = {}
    for i = 1, #segments do
        copy[i] = { col = segments[i].col, row = segments[i].row }
    end
    return copy
end

function Snake.new(opts)
    opts = opts or {}
    local self = setmetatable({
        startCol = opts.startCol or Config.SNAKE.START_COL,
        startRow = opts.startRow or Config.SNAKE.START_ROW,
        initialLength = opts.initialLength or Config.SNAKE.INITIAL_LENGTH,
        minLength = opts.minLength or Config.SNAKE.MIN_LENGTH,
        startDirection = opts.startDirection or Config.SNAKE.START_DIRECTION,
        maxQueueSize = opts.maxQueueSize or Config.SNAKE.INPUT_QUEUE_MAX,
        segments = {},
        prevSegments = {},
        direction = Config.SNAKE.START_DIRECTION,
        inputQueue = {},
        pendingGrowth = 0,
        wrappedLastTick = false,
    }, Snake)
    self:reset()
    return self
end

function Snake:reset()
    self.direction = self.startDirection
    self.inputQueue = {}
    self.pendingGrowth = 0
    self.wrappedLastTick = false
    self.segments = {}

    local delta = DIRECTION_DELTAS[self.startDirection] or DIRECTION_DELTAS.right
    for i = 1, self.initialLength do
        local offset = i - 1
        self.segments[i] = {
            col = self.startCol - delta.dx * offset,
            row = self.startRow - delta.dy * offset,
        }
    end
    self.prevSegments = copySegments(self.segments)
end

function Snake:getHead()
    return self.segments[1]
end

function Snake:getTail()
    return self.segments[#self.segments]
end

function Snake:getLength()
    return #self.segments
end

function Snake:getQueueLength()
    return #self.inputQueue
end

function Snake:willTailVacate()
    return self.pendingGrowth <= 0
end

function Snake:enqueueDirection(dir)
    if not DIRECTION_DELTAS[dir] then
        return false
    end
    if #self.inputQueue >= self.maxQueueSize then
        return false
    end

    local reference = (#self.inputQueue > 0) and self.inputQueue[#self.inputQueue] or self.direction
    if dir == reference or dir == OPPOSITE_DIRECTION[reference] then
        return false
    end

    self.inputQueue[#self.inputQueue + 1] = dir
    return true
end

function Snake:consumeDirection()
    if #self.inputQueue > 0 then
        self.direction = table.remove(self.inputQueue, 1)
    end
    return self.direction
end

function Snake:peekNextHead()
    local head = self.segments[1]
    local delta = DIRECTION_DELTAS[self.direction]
    return head.col + delta.dx, head.row + delta.dy
end

function Snake:addGrowth(amount)
    if amount and amount > 0 then
        self.pendingGrowth = self.pendingGrowth + amount
    end
end

function Snake:advance(nextCol, nextRow, didWrap)
    self.prevSegments = copySegments(self.segments)
    self.wrappedLastTick = didWrap and true or false

    table.insert(self.segments, 1, { col = nextCol, row = nextRow })

    local removedTail = nil
    if self.pendingGrowth > 0 then
        self.pendingGrowth = self.pendingGrowth - 1
    else
        removedTail = table.remove(self.segments)
    end

    return removedTail
end

function Snake:shrink(count)
    local removed = {}
    if not count or count <= 0 then
        return removed
    end

    local removable = math.max(0, #self.segments - self.minLength)
    local toRemove = math.min(count, removable)
    for _ = 1, toRemove do
        local seg = table.remove(self.segments)
        if seg then
            removed[#removed + 1] = seg
        end
    end

    if toRemove > 0 then
        while #self.prevSegments > #self.segments do
            table.remove(self.prevSegments)
        end
    end

    return removed
end

return Snake
