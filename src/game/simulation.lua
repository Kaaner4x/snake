-- Faz 4: Sabit Mantık Adımı (Fixed Timestep) Simülasyon Motoru
-- Kombo, 5 Bonus/Power-Up (Ghost Grace dahil), Harita Engelleri, Dinamik Hız ve Olay Kuyruğu
-- Saf Lua (LÖVE bağımsız — birim test edilebilir)

local Config = require("src.config")
local Board = require("src.game.board")
local Snake = require("src.game.snake")
local FoodSpawner = require("src.game.food_spawner")
local Powerups = require("src.game.powerups")
local Levels = require("src.game.levels")

local Simulation = {}
Simulation.__index = Simulation

local function resolveMode(modeId)
    if type(modeId) == "string" and Config.MODES[modeId] then
        return modeId
    end
    return Config.DEFAULT_MODE
end

local function resolveMap(modeId, mapId)
    local modeCfg = Config.MODES[modeId]
    if not modeCfg or not modeCfg.obstaclesEnabled then
        return "open"
    end
    if Levels.exists(mapId) then
        return mapId
    end
    return modeCfg.defaultMap or "open"
end

function Simulation.new(opts)
    opts = opts or {}
    local mode = resolveMode(opts.mode)
    local map = resolveMap(mode, opts.map)
    local rng = opts.rng or math.random

    local self = setmetatable({
        mode = mode,
        map = map,
        rng = rng,
        board = Board.new(opts.cols, opts.rows),
        snake = Snake.new(opts.snake),
        foodSpawner = FoodSpawner.new(rng),
        powerups = Powerups.new(),
        food = nil,
        bonusItem = nil,
        score = 0,
        standardFoodEaten = 0,
        comboMultiplier = 1,
        comboTimer = 0,
        foodSinceBonus = 0,
        nextBonusThreshold = Config.POWERUPS.SPAWN_MIN_FOOD_INTERVAL,
        ghostGraceActive = false,
        ghostGraceTicks = 0,
        accumulator = 0,
        alpha = 0,
        tickCount = 0,
        elapsedTime = 0,
        isGameOver = false,
        isWon = false,
        endReason = nil,
        events = {},
    }, Simulation)
    self:reset()
    return self
end

function Simulation:getModeConfig()
    return Config.MODES[self.mode] or Config.MODES[Config.DEFAULT_MODE]
end

function Simulation:pushEvent(ev)
    self.events[#self.events + 1] = ev
end

function Simulation:drainEvents()
    local drained = self.events
    self.events = {}
    return drained
end

function Simulation:rollBonusThreshold()
    return self.rng(Config.POWERUPS.SPAWN_MIN_FOOD_INTERVAL, Config.POWERUPS.SPAWN_MAX_FOOD_INTERVAL)
end

function Simulation:reset()
    local modeCfg = self:getModeConfig()
    self.map = resolveMap(self.mode, self.map)

    self.board:clear()
    if modeCfg.obstaclesEnabled and self.map ~= "open" then
        Levels.apply(self.board, self.map)
    end

    self.snake:reset()
    self.powerups:reset()

    for _, seg in ipairs(self.snake.segments) do
        self.board:addSnakeSegment(seg.col, seg.row)
    end

    self.bonusItem = nil
    self.score = 0
    self.standardFoodEaten = 0
    self.comboMultiplier = 1
    self.comboTimer = 0
    self.foodSinceBonus = 0
    self.nextBonusThreshold = self:rollBonusThreshold()
    self.ghostGraceActive = false
    self.ghostGraceTicks = 0
    self.accumulator = 0
    self.alpha = 0
    self.tickCount = 0
    self.elapsedTime = 0
    self.isGameOver = false
    self.isWon = false
    self.endReason = nil
    self.events = {}

    self.food = self.foodSpawner:spawnStandard(self.board)
    if not self.food then
        self.isWon = true
        self.isGameOver = true
        self.endReason = "won"
        self:pushEvent({
            type = "game_over",
            reason = "won",
            isWon = true,
            col = self.snake:getHead().col,
            row = self.snake:getHead().row,
        })
    end
end

function Simulation:isGhostProtected()
    return self.powerups:isActive("ghost") or self.ghostGraceActive
end

function Simulation:isHeadOnUnsafeCell()
    local head = self.snake:getHead()
    if not head then
        return false
    end
    return self.board:hasObstacle(head.col, head.row)
        or self.board:getSnakeCount(head.col, head.row) > 1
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

function Simulation:awardFoodScore(basePoints)
    local modeCfg = self:getModeConfig()
    if modeCfg.comboEnabled then
        if self.comboTimer > 0 then
            self.comboMultiplier = math.min(self.comboMultiplier + 1, Config.SCORING.COMBO_MAX)
        else
            self.comboMultiplier = 1
        end
        self.comboTimer = Config.SCORING.COMBO_WINDOW_SEC
    else
        self.comboMultiplier = 1
        self.comboTimer = 0
    end

    local earned = basePoints * self.comboMultiplier * self.powerups:getScoreMultiplier()
    self.score = self.score + earned
    return earned, self.comboMultiplier
end

function Simulation:clearBonusFromBoard()
    if not self.bonusItem then
        return
    end
    local col, row = self.bonusItem.col, self.bonusItem.row
    if self.board:getCell(col, row) == Board.CELL.POWERUP then
        if self.board:hasObstacle(col, row) then
            self.board:setCell(col, row, Board.CELL.WALL)
        elseif self.board:hasSnake(col, row) then
            self.board:setCell(col, row, Board.CELL.SNAKE)
        else
            self.board:setCell(col, row, Board.CELL.EMPTY)
        end
    end
end

function Simulation:triggerGameOver(reason, col, row, isWon)
    self.isGameOver = true
    self.isWon = isWon and true or false
    self.endReason = reason
    self:pushEvent({
        type = "game_over",
        reason = reason,
        isWon = self.isWon,
        col = col,
        row = row,
    })
end

function Simulation:step()
    if self.isGameOver then
        return false
    end

    self.snake:consumeDirection()
    local nextCol, nextRow = self.snake:peekNextHead()
    local ghostProtected = self:isGhostProtected()
    local didWrap = false

    if not self.board:isInBounds(nextCol, nextRow) then
        if ghostProtected then
            nextCol, nextRow, didWrap = self.board:wrap(nextCol, nextRow)
        else
            local head = self.snake:getHead()
            self:triggerGameOver("wall", head.col, head.row, false)
            return false
        end
    end

    local ateStandardFood = (self.food ~= nil)
        and (nextCol == self.food.col)
        and (nextRow == self.food.row)
    local ateBonusItem = (self.bonusItem ~= nil)
        and (nextCol == self.bonusItem.col)
        and (nextRow == self.bonusItem.row)
    local ateGoldenFood = ateBonusItem and (self.bonusItem.id == "golden_food")
    local willGrowThisStep = ateStandardFood or ateGoldenFood

    -- Kuyruk ucu kuralı: Yılan bu adımda büyümüyorsa ve kuyruk hücresinde başka segment yoksa güvenle girebilir.
    local tail = self.snake:getTail()
    local enteringVacatingTail = (not willGrowThisStep)
        and self.snake:willTailVacate()
        and tail ~= nil
        and tail.col == nextCol
        and tail.row == nextRow
        and self.board:getSnakeCount(nextCol, nextRow) <= 1

    if not ghostProtected then
        if self.board:hasObstacle(nextCol, nextRow) then
            self:triggerGameOver("obstacle", nextCol, nextRow, false)
            return false
        end
        if self.board:hasSnake(nextCol, nextRow) and not enteringVacatingTail then
            self:triggerGameOver("self", nextCol, nextRow, false)
            return false
        end
    end

    if willGrowThisStep then
        self.snake:addGrowth(1)
    end

    local removedTail = self.snake:advance(nextCol, nextRow, didWrap)
    self.board:addSnakeSegment(nextCol, nextRow)
    if removedTail then
        self.board:removeSnakeSegment(removedTail.col, removedTail.row)
    end

    self.tickCount = self.tickCount + 1

    -- Ghost süre bitişi uç durumu (ghostGrace): maks. 3 tick içinde güvenli hücreye çıkılmalı
    if self.ghostGraceActive then
        self.ghostGraceTicks = self.ghostGraceTicks + 1
        if not self:isHeadOnUnsafeCell() then
            self.ghostGraceActive = false
            self.ghostGraceTicks = 0
        elseif self.ghostGraceTicks >= Config.POWERUPS.ITEMS.ghost.expiryGraceMaxTicks then
            self.ghostGraceActive = false
            local reason = self.board:hasObstacle(nextCol, nextRow) and "obstacle" or "self"
            self:triggerGameOver(reason, nextCol, nextRow, false)
            return false
        end
    end

    if ateBonusItem then
        local picked = self.bonusItem
        self.bonusItem = nil

        if picked.id == "golden_food" then
            local points, combo = self:awardFoodScore(Config.SCORING.GOLDEN_FOOD_POINTS)
            self:pushEvent({
                type = "eat_golden",
                col = nextCol,
                row = nextRow,
                points = points,
                combo = combo,
                isGolden = true,
            })
        elseif picked.id == "shrink" then
            local removed = self.snake:shrink(Config.POWERUPS.ITEMS.shrink.segmentsRemoved)
            for _, seg in ipairs(removed) do
                self.board:removeSnakeSegment(seg.col, seg.row)
            end
            self:pushEvent({
                type = "pickup_powerup",
                id = "shrink",
                col = nextCol,
                row = nextRow,
                removedSegments = #removed,
            })
        else
            self.powerups:activate(picked.id)
            if picked.id == "ghost" then
                self.ghostGraceActive = false
                self.ghostGraceTicks = 0
            end
            self:pushEvent({
                type = "pickup_powerup",
                id = picked.id,
                col = nextCol,
                row = nextRow,
            })
        end
    end

    if ateStandardFood then
        local points, combo = self:awardFoodScore(Config.SCORING.STANDARD_FOOD_POINTS)
        self.standardFoodEaten = self.standardFoodEaten + 1
        self:pushEvent({
            type = "eat_food",
            col = nextCol,
            row = nextRow,
            points = points,
            combo = combo,
            isGolden = false,
        })

        -- Son boş hücre bonus öğeyle doluysa standart yem için boşalt (erken kazanmayı önle)
        if self.board:countFreeCells() == 0 and self.bonusItem ~= nil then
            self:clearBonusFromBoard()
            self.bonusItem = nil
        end

        self.food = self.foodSpawner:spawnStandard(self.board)
        if not self.food then
            self:triggerGameOver("won", nextCol, nextRow, true)
            return true
        end

        local modeCfg = self:getModeConfig()
        if modeCfg.powerupsEnabled then
            self.foodSinceBonus = self.foodSinceBonus + 1
            if self.foodSinceBonus >= self.nextBonusThreshold and self.bonusItem == nil then
                local spawned = self.foodSpawner:spawnBonus(self.board, self.snake:getLength())
                if spawned then
                    self.bonusItem = spawned
                    self.foodSinceBonus = 0
                    self.nextBonusThreshold = self:rollBonusThreshold()
                    self:pushEvent({
                        type = "spawn_powerup",
                        id = spawned.id,
                        col = spawned.col,
                        row = spawned.row,
                    })
                end
            end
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
    self.elapsedTime = self.elapsedTime + dt

    local expired = self.powerups:update(dt)
    for _, id in ipairs(expired) do
        if id == "ghost" and self:isHeadOnUnsafeCell() then
            self.ghostGraceActive = true
            self.ghostGraceTicks = 0
        end
        self:pushEvent({
            type = "powerup_expired",
            id = id,
        })
    end

    if self.comboTimer > 0 then
        self.comboTimer = math.max(0, self.comboTimer - dt)
        if self.comboTimer == 0 then
            self.comboMultiplier = 1
        end
    end

    if self.bonusItem then
        self.bonusItem.remainingSec = self.bonusItem.remainingSec - dt
        if self.bonusItem.remainingSec <= 0 then
            local expiredBonus = self.bonusItem
            self:clearBonusFromBoard()
            self.bonusItem = nil
            self:pushEvent({
                type = "bonus_despawned",
                id = expiredBonus.id,
                col = expiredBonus.col,
                row = expiredBonus.row,
            })
        end
    end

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
