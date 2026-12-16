-- Sabit Mantık Adımı (Fixed Timestep) Simülasyon Motoru
-- Modlar: Classic, Arcade, Time Attack, Zen, Campaign
-- Mekanikler: Kombo, 7 Bonus/Power-Up (Ghost Grace, Magnet, Shield dahil), Işınlanma Portalları, Dinamik Hız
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

local function resolveMap(modeId, mapId, campaignLevel)
    local modeCfg = Config.MODES[modeId]
    if not modeCfg or not modeCfg.obstaclesEnabled then
        return "open"
    end
    if modeCfg.campaignMode then
        local lvl = Levels.getCampaignLevel(campaignLevel or 1)
        return lvl.map
    end
    if Levels.exists(mapId) then
        return mapId
    end
    return modeCfg.defaultMap or "open"
end

function Simulation.new(opts)
    opts = opts or {}
    local mode = resolveMode(opts.mode)
    local campaignLevel = math.max(1, math.min(Levels.getCampaignCount(), math.floor(opts.campaignLevel or 1)))
    local map = resolveMap(mode, opts.map, campaignLevel)
    local rng = opts.rng or math.random

    local self = setmetatable({
        mode = mode,
        map = map,
        campaignLevel = campaignLevel,
        campaignTargetFood = nil,
        campaignBaseSpeed = nil,
        campaignName = nil,
        campaignRewardCoins = 0,
        portalsOverride = opts.portalsEnabled,
        rng = rng,
        board = Board.new(opts.cols, opts.rows),
        snake = Snake.new(opts.snake),
        foodSpawner = FoodSpawner.new(rng),
        powerups = Powerups.new(),
        food = nil,
        bonusItem = nil,
        score = 0,
        standardFoodEaten = 0,
        goldenFoodEaten = 0,
        powerupsCollected = 0,
        comboMultiplier = 1,
        comboTimer = 0,
        maxComboReached = 1,
        maxLengthReached = Config.SNAKE.INITIAL_LENGTH,
        ghostWallWraps = 0,
        portalsUsed = 0,
        shieldSaves = 0,
        shieldActive = false,
        shieldInvulnTimer = 0,
        timeRemaining = nil,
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

function Simulation:isZenMode()
    local cfg = self:getModeConfig()
    return cfg.zenMode == true
end

function Simulation:isTimedMode()
    local cfg = self:getModeConfig()
    return cfg.timedMode == true
end

function Simulation:isCampaignMode()
    local cfg = self:getModeConfig()
    return cfg.campaignMode == true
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

function Simulation:shouldSpawnPortals()
    if self.portalsOverride ~= nil then
        return self.portalsOverride == true
    end
    local modeCfg = self:getModeConfig()
    if not modeCfg.portalsEnabled then
        return false
    end
    if self.board.cols < 10 or self.board.rows < 10 then
        return false
    end
    if self:isCampaignMode() then
        local lvl = Levels.getCampaignLevel(self.campaignLevel)
        return lvl.portals == true
    end
    return true
end

function Simulation:reset()
    local modeCfg = self:getModeConfig()
    self.map = resolveMap(self.mode, self.map, self.campaignLevel)

    self.campaignTargetFood = nil
    self.campaignBaseSpeed = nil
    self.campaignName = nil
    self.campaignRewardCoins = 0
    if modeCfg.campaignMode then
        local lvl = Levels.getCampaignLevel(self.campaignLevel)
        self.campaignTargetFood = lvl.targetFood
        self.campaignBaseSpeed = lvl.baseSpeed
        self.campaignName = lvl.name
        self.campaignRewardCoins = lvl.rewardCoins or 0
    end

    self.board:clear()
    if modeCfg.obstaclesEnabled and self.map ~= "open" then
        Levels.apply(self.board, self.map)
    end

    self.snake:reset()
    self.powerups:reset()

    for _, seg in ipairs(self.snake.segments) do
        self.board:addSnakeSegment(seg.col, seg.row)
    end

    if self:shouldSpawnPortals() then
        local p1, p2 = Levels.getPortalPair(self.map)
        self.board:setPortals(p1, p2)
    end

    self.bonusItem = nil
    self.score = 0
    self.standardFoodEaten = 0
    self.goldenFoodEaten = 0
    self.powerupsCollected = 0
    self.comboMultiplier = 1
    self.comboTimer = 0
    self.maxComboReached = 1
    self.maxLengthReached = self.snake:getLength()
    self.ghostWallWraps = 0
    self.portalsUsed = 0
    self.shieldSaves = 0
    self.shieldActive = false
    self.shieldInvulnTimer = 0
    self.timeRemaining = modeCfg.timedMode and Config.TIMING.TIME_ATTACK_START_SEC or nil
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

function Simulation:isShieldInvulnerable()
    return self.shieldInvulnTimer > 0
end

function Simulation:isCollisionProtected()
    return self:isGhostProtected() or self:isZenMode() or self:isShieldInvulnerable()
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
    local startSpeed = self.campaignBaseSpeed or Config.SPEED.BASE_CELLS_PER_SEC
    local baseSpeed = math.min(
        startSpeed + speedLevel * Config.SPEED.STEP_CELLS_PER_SEC,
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
        if self.comboMultiplier > self.maxComboReached then
            self.maxComboReached = self.comboMultiplier
        end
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
        elseif self.board:isPortal(col, row) then
            self.board:setCell(col, row, Board.CELL.PORTAL)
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

function Simulation:_handleStandardFoodConsumed(col, row, magnetPulled)
    local points, combo = self:awardFoodScore(Config.SCORING.STANDARD_FOOD_POINTS)
    self.standardFoodEaten = self.standardFoodEaten + 1

    local timeBonus = 0
    if self:isTimedMode() and self.timeRemaining ~= nil then
        timeBonus = Config.TIMING.TIME_ATTACK_FOOD_BONUS_SEC
        self.timeRemaining = self.timeRemaining + timeBonus
    end

    self:pushEvent({
        type = "eat_food",
        col = col,
        row = row,
        points = points,
        combo = combo,
        isGolden = false,
        timeBonus = timeBonus,
        magnetPulled = magnetPulled and true or false,
    })

    -- Bölüm modu hedef kontrolü
    if self:isCampaignMode() and self.campaignTargetFood and self.standardFoodEaten >= self.campaignTargetFood then
        self:triggerGameOver("level_clear", col, row, true)
        return true
    end

    -- Son boş hücre bonus öğeyle doluysa standart yem için boşalt (erken kazanmayı önle)
    if self.board:countFreeCells() == 0 and self.bonusItem ~= nil then
        self:clearBonusFromBoard()
        self.bonusItem = nil
    end

    self.food = self.foodSpawner:spawnStandard(self.board)
    if not self.food then
        self:triggerGameOver("won", col, row, true)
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

    return false
end

function Simulation:_handleGoldenFoodConsumed(col, row, magnetPulled)
    local points, combo = self:awardFoodScore(Config.SCORING.GOLDEN_FOOD_POINTS)
    self.goldenFoodEaten = self.goldenFoodEaten + 1

    local timeBonus = 0
    if self:isTimedMode() and self.timeRemaining ~= nil then
        timeBonus = Config.TIMING.TIME_ATTACK_GOLDEN_BONUS_SEC
        self.timeRemaining = self.timeRemaining + timeBonus
    end

    self:pushEvent({
        type = "eat_golden",
        col = col,
        row = row,
        points = points,
        combo = combo,
        isGolden = true,
        timeBonus = timeBonus,
        magnetPulled = magnetPulled and true or false,
    })
end

function Simulation:_applyMagnetPull()
    if not self.powerups:isActive("magnet") or self.isGameOver then
        return
    end
    local head = self.snake:getHead()
    if not head then
        return
    end
    local radius = (Config.POWERUPS.ITEMS.magnet and Config.POWERUPS.ITEMS.magnet.radius) or 2

    -- Standart yem menzildeyse otomatik çek
    if self.food then
        local dist = math.max(math.abs(head.col - self.food.col), math.abs(head.row - self.food.row))
        if dist > 0 and dist <= radius then
            local fc, fr = self.food.col, self.food.row
            if self.board:getCell(fc, fr) == Board.CELL.FOOD then
                self.board:setCell(fc, fr, Board.CELL.EMPTY)
            end
            self.snake:addGrowth(1)
            self:pushEvent({
                type = "magnet_pull",
                fromCol = fc,
                fromRow = fr,
                toCol = head.col,
                toRow = head.row,
                isGolden = false,
            })
            self:_handleStandardFoodConsumed(head.col, head.row, true)
            if self.isGameOver then
                return
            end
        end
    end

    -- Altın yem menzildeyse otomatik çek
    if self.bonusItem and self.bonusItem.id == "golden_food" then
        local dist = math.max(math.abs(head.col - self.bonusItem.col), math.abs(head.row - self.bonusItem.row))
        if dist > 0 and dist <= radius then
            local bc, br = self.bonusItem.col, self.bonusItem.row
            self:clearBonusFromBoard()
            self.bonusItem = nil
            self.snake:addGrowth(1)
            self:pushEvent({
                type = "magnet_pull",
                fromCol = bc,
                fromRow = br,
                toCol = head.col,
                toRow = head.row,
                isGolden = true,
            })
            self:_handleGoldenFoodConsumed(head.col, head.row, true)
        end
    end
end

function Simulation:_consumeShield(reason, col, row)
    self.shieldActive = false
    self.shieldInvulnTimer = (Config.POWERUPS.ITEMS.shield and Config.POWERUPS.ITEMS.shield.invulnDurationSec) or 1.0
    self.shieldSaves = self.shieldSaves + 1
    self:pushEvent({
        type = "shield_break",
        reason = reason,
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
    local collisionProtected = self:isCollisionProtected()
    local didWrap = false
    local didWallWrap = false
    local didTeleport = false
    local teleportFromCol, teleportFromRow, teleportPortalId = nil, nil, nil

    if not self.board:isInBounds(nextCol, nextRow) then
        if collisionProtected then
            nextCol, nextRow, didWrap = self.board:wrap(nextCol, nextRow)
            didWallWrap = didWrap
        elseif self.shieldActive then
            nextCol, nextRow, didWrap = self.board:wrap(nextCol, nextRow)
            didWallWrap = didWrap
            self:_consumeShield("wall", nextCol, nextRow)
            collisionProtected = true
        else
            local head = self.snake:getHead()
            self:triggerGameOver("wall", head.col, head.row, false)
            return false
        end
    end

    -- Işınlanma Portalı kontrolü
    local destCol, destRow, portalId = self.board:getPortalDestination(nextCol, nextRow)
    if destCol and destRow then
        teleportFromCol, teleportFromRow, teleportPortalId = nextCol, nextRow, portalId
        nextCol, nextRow = destCol, destRow
        didTeleport = true
        didWrap = true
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

    if not collisionProtected then
        if self.board:hasObstacle(nextCol, nextRow) then
            if self.shieldActive then
                self:_consumeShield("obstacle", nextCol, nextRow)
                collisionProtected = true
            else
                self:triggerGameOver("obstacle", nextCol, nextRow, false)
                return false
            end
        end
        if not collisionProtected and self.board:hasSnake(nextCol, nextRow) and not enteringVacatingTail then
            if self.shieldActive then
                self:_consumeShield("self", nextCol, nextRow)
                collisionProtected = true
            else
                self:triggerGameOver("self", nextCol, nextRow, false)
                return false
            end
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

    local currentLen = self.snake:getLength()
    if currentLen > self.maxLengthReached then
        self.maxLengthReached = currentLen
    end

    self.tickCount = self.tickCount + 1

    if didWallWrap and self.powerups:isActive("ghost") then
        self.ghostWallWraps = self.ghostWallWraps + 1
    end

    if didTeleport then
        self.portalsUsed = self.portalsUsed + 1
        self:pushEvent({
            type = "teleport",
            fromCol = teleportFromCol,
            fromRow = teleportFromRow,
            toCol = nextCol,
            toRow = nextRow,
            portalId = teleportPortalId,
        })
    end

    -- Ghost / Shield süre bitişi uç durumu (ghostGrace): maks. 3 tick içinde güvenli hücreye çıkılmalı
    if self.ghostGraceActive and not self:isZenMode() and not self:isShieldInvulnerable() then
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
            self:_handleGoldenFoodConsumed(nextCol, nextRow, false)
        elseif picked.id == "shrink" then
            self.powerupsCollected = self.powerupsCollected + 1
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
        elseif picked.id == "shield" then
            self.powerupsCollected = self.powerupsCollected + 1
            self.shieldActive = true
            self:pushEvent({
                type = "pickup_powerup",
                id = "shield",
                col = nextCol,
                row = nextRow,
            })
        else
            self.powerupsCollected = self.powerupsCollected + 1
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
        local ended = self:_handleStandardFoodConsumed(nextCol, nextRow, false)
        if ended then
            return true
        end
    end

    -- Mıknatıs aktifse 2 hücre menzildeki yemleri otomatik çek
    self:_applyMagnetPull()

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

    -- Zamana Karşı (Time Attack) geri sayımı
    if self:isTimedMode() and self.timeRemaining ~= nil then
        self.timeRemaining = math.max(0, self.timeRemaining - dt)
        if self.timeRemaining <= 0 then
            local head = self.snake:getHead()
            self:triggerGameOver("time_up", head and head.col or 1, head and head.row or 1, false)
            self.accumulator = 0
            self.alpha = 1
            return 0
        end
    end

    -- Kalkan dokunulmazlık sayacı
    if self.shieldInvulnTimer > 0 then
        self.shieldInvulnTimer = math.max(0, self.shieldInvulnTimer - dt)
        if self.shieldInvulnTimer == 0 and not self:isZenMode() and not self.powerups:isActive("ghost") then
            if self:isHeadOnUnsafeCell() then
                self.ghostGraceActive = true
                self.ghostGraceTicks = 0
            end
        end
    end

    local expired = self.powerups:update(dt)
    for _, id in ipairs(expired) do
        if id == "ghost" and not self:isZenMode() and not self:isShieldInvulnerable() and self:isHeadOnUnsafeCell() then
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

function Simulation:getRunSummary()
    return {
        mode = self.mode,
        map = self.map,
        score = self.score,
        standardFoodEaten = self.standardFoodEaten,
        goldenFoodEaten = self.goldenFoodEaten,
        totalFoodEaten = self.standardFoodEaten + self.goldenFoodEaten,
        powerupsCollected = self.powerupsCollected,
        maxCombo = self.maxComboReached,
        maxLength = self.maxLengthReached,
        ghostWallWraps = self.ghostWallWraps,
        portalsUsed = self.portalsUsed,
        shieldSaves = self.shieldSaves,
        campaignLevel = self.campaignLevel,
        campaignCleared = self:isCampaignMode() and self.isWon and self.endReason == "level_clear",
        campaignRewardCoins = (self:isCampaignMode() and self.isWon and self.endReason == "level_clear") and self.campaignRewardCoins or 0,
        isWon = self.isWon,
        endReason = self.endReason,
    }
end

return Simulation
