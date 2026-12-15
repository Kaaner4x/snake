-- Faz 3: Sabit Mantık Adımı (Fixed Timestep) Simülasyon Motoru
-- Saf Lua (LÖVE bağımsız — birim test edilebilir)

local Config = require("src.config")
local Board = require("src.game.board")
local Snake = require("src.game.snake")
local FoodSpawner = require("src.game.food_spawner")
local Powerups = require("src.game.powerups")

local Simulation = {}
Simulation.__index = Simulation

function Simulation.new(opts)
    opts = opts or {}
    local self = setmetatable({
        mode = opts.mode or Config.DEFAULT_MODE,
        board = Board.new(opts.cols, opts.rows),
        snake = Snake.new(opts.snake),
        foodSpawner = FoodSpawner.new(opts.rng),
        powerups = Powerups.new(),
        food = nil,
        score = 0,
        standardFoodEaten = 0,
        accumulator = 0,
        alpha = 0,
        tickCount = 0,
        isGameOver = false,
        isWon = false,
        endReason = nil,
    }, Simulation)
    self:reset()
    return self
end

function Simulation:reset()
    self.board:clear()
    self.snake:reset()
    self.powerups:reset()

    for _, seg in ipairs(self.snake.segments) do
        self.board:addSnakeSegment(seg.col, seg.row)
    end

    self.score = 0
    self.standardFoodEaten = 0
    self.accumulator = 0
    self.alpha = 0
    self.tickCount = 0
    self.isGameOver = false
    self.isWon = false
    self.endReason = nil

    self.food = self.foodSpawner:spawnStandard(self.board)
    if not self.food then
        self.isWon = true
        self.isGameOver = true
        self.endReason = "won"
    end
end

function Simulation:getCellsPerSecond()
    local speedLevel = math.floor(self.standardFoodEaten / Config.SPEED.FOOD_PER_SPEED_STEP)
    local baseSpeed = math.min(
        Config.SPEED.BASE_CELLS_PER_SEC + speedLevel * Config.SPEED.STEP_CELLS_PER_SEC,
        Config.SPEED.MAX_CELLS_PER_SEC
    )
    return baseSpeed * self.powerups:getSpeedMultiplier()
end

function Simulation:getTickDuration()
    return 1.0 / self:getCellsPerSecond()
end

function Simulation:enqueueDirection(dir)
    if self.isGameOver then
        return false
    end
    return self.snake:enqueueDirection(dir)
end

function Simulation:step()
    if self.isGameOver then
        return false
    end

    self.snake:consumeDirection()
    local nextCol, nextRow = self.snake:peekNextHead()
    local ghostActive = self.powerups:isActive("ghost")
    local didWrap = false

    if not self.board:isInBounds(nextCol, nextRow) then
        if ghostActive then
            nextCol, nextRow, didWrap = self.board:wrap(nextCol, nextRow)
        else
            self.isGameOver = true
            self.endReason = "wall"
            return false
        end
    end

    local targetCell = self.board:getCell(nextCol, nextRow)
    local ateFood = (targetCell == Board.CELL.FOOD)

    -- Kuyruk ucu kuralı: Yılan bu adımda büyümüyorsa ve kuyruk hücresinde başka segment yoksa güvenle girebilir.
    local tail = self.snake:getTail()
    local enteringVacatingTail = (not ateFood)
        and self.snake:willTailVacate()
        and tail ~= nil
        and tail.col == nextCol
        and tail.row == nextRow
        and self.board:getSnakeCount(nextCol, nextRow) <= 1

    if not ghostActive then
        if self.board:hasObstacle(nextCol, nextRow) then
            self.isGameOver = true
            self.endReason = "obstacle"
            return false
        end
        if self.board:hasSnake(nextCol, nextRow) and not enteringVacatingTail then
            self.isGameOver = true
            self.endReason = "self"
            return false
        end
    end

    if ateFood then
        self.snake:addGrowth(1)
    end

    local removedTail = self.snake:advance(nextCol, nextRow, didWrap)
    self.board:addSnakeSegment(nextCol, nextRow)
    if removedTail then
        self.board:removeSnakeSegment(removedTail.col, removedTail.row)
    end

    self.tickCount = self.tickCount + 1

    if ateFood then
        self.standardFoodEaten = self.standardFoodEaten + 1
        self.score = self.score + Config.SCORING.STANDARD_FOOD_POINTS * self.powerups:getScoreMultiplier()
        self.food = self.foodSpawner:spawnStandard(self.board)
        if not self.food then
            self.isWon = true
            self.isGameOver = true
            self.endReason = "won"
        end
    end

    return true
end

function Simulation:update(dt)
    if self.isGameOver then
        return 0
    end
    if type(dt) ~= "number" or dt ~= dt then
        return 0
    end

    -- Mobil arka plandan dönüşte dev dt sıçramasını sınırla (spiral of death koruması)
    dt = math.min(math.max(dt, 0), Config.SPEED.MAX_DT)
    self.powerups:update(dt)

    self.accumulator = self.accumulator + dt
    local steps = 0

    while self.accumulator >= self:getTickDuration() do
        local tickDuration = self:getTickDuration()
        self.accumulator = self.accumulator - tickDuration
        self:step()
        steps = steps + 1
        if self.isGameOver then
            self.accumulator = 0
            break
        end
    end

    if self.isGameOver then
        self.alpha = 1
    else
        self.alpha = math.min(self.accumulator / self:getTickDuration(), 1)
    end

    return steps
end

return Simulation
