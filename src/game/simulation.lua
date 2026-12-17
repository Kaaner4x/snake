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
local Cards = require("src.game.cards")
local DynamicMap = require("src.game.dynamic_map")
local AiSnake = require("src.game.ai_snake")
local Boss = require("src.game.boss")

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
        dynamicMapOverride = opts.dynamicMapEnabled,
        rivalsOverride = opts.rivalsEnabled,
        bossOverride = opts.bossEnabled,
        stormOverride = opts.stormEnabled,
        cardsOverride = opts.cardsEnabled,
        rng = rng,
        board = Board.new(opts.cols, opts.rows),
        snake = Snake.new(opts.snake),
        foodSpawner = FoodSpawner.new(rng),
        powerups = Powerups.new(),
        dynamicMap = DynamicMap.new(opts.cols, opts.rows),
        rivals = {},
        rivalRespawnTimer = 0,
        rivalsDefeated = 0,
        boss = nil,
        bossDefeated = false,
        extraFoods = {},
        abilityEnergy = 0,
        dashTimer = 0,
        speedPadTimer = 0,
        iceTimer = 0,
        ownedCards = {},
        pendingCardDraft = nil,
        cardsChosen = 0,
        bombTailCounter = 0,
        reversesTriggered = 0,
        breakablesDestroyed = 0,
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

    local lvlCfg = modeCfg.campaignMode and Levels.getCampaignLevel(self.campaignLevel) or nil
    local dynEnabled = self.dynamicMapOverride
    if dynEnabled == nil then
        dynEnabled = (self.mode ~= "classic") and (self.board.cols >= 12 and self.board.rows >= 15)
    end
    local stormEnabled = self.stormOverride
    if stormEnabled == nil then
        stormEnabled = (lvlCfg ~= nil and lvlCfg.storm == true)
    end
    self.dynamicMap:setup(self.board, self.map, {
        enabled = dynEnabled,
        hazardsEnabled = not modeCfg.zenMode,
        stormEnabled = stormEnabled,
    })

    self.rivals = {}
    self.rivalRespawnTimer = 0
    self.rivalsDefeated = 0
    local wantRivals = self.rivalsOverride
    if wantRivals == nil then
        if lvlCfg then
            wantRivals = (lvlCfg.rivals or 0) > 0
        else
            wantRivals = (self.mode == "arcade") and (self.board.cols >= 12 and self.board.rows >= 15)
        end
    end
    if wantRivals then
        self:_spawnRival()
    end

    self.boss = nil
    self.bossDefeated = false
    local wantBoss = self.bossOverride
    if wantBoss == nil then
        wantBoss = (lvlCfg ~= nil and lvlCfg.boss == true)
    end
    if wantBoss and self.board.cols >= 10 and self.board.rows >= 12 then
        self.boss = Boss.new(self.board.cols, self.board.rows)
        self.boss:spawnCore(self.board, self.rng)
    end

    self.extraFoods = {}
    self.abilityEnergy = 0
    self.dashTimer = 0
    self.speedPadTimer = 0
    self.iceTimer = 0
    self.ownedCards = {}
    self.pendingCardDraft = nil
    self.cardsChosen = 0
    self.bombTailCounter = 0
    self.reversesTriggered = 0
    self.breakablesDestroyed = 0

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

function Simulation:isDashing()
    return self.dashTimer > 0
end

function Simulation:isControlsInverted()
    return self.powerups:isActive("poison_fruit")
end

function Simulation:addEnergy(amount)
    if not amount or amount <= 0 then
        return
    end
    self.abilityEnergy = math.min(Config.ABILITIES.MAX_ENERGY, self.abilityEnergy + amount)
end

function Simulation:getDashCost()
    return math.floor(Config.ABILITIES.DASH.cost * Cards.getAbilityCostMultiplier(self.ownedCards) + 0.5)
end

function Simulation:getShockwaveCost()
    return math.floor(Config.ABILITIES.SHOCKWAVE.cost * Cards.getAbilityCostMultiplier(self.ownedCards) + 0.5)
end

function Simulation:activateDash()
    if self.isGameOver or self.mode == "classic" then
        return false
    end
    local cost = self:getDashCost()
    if self.abilityEnergy < cost or self.dashTimer > 0 then
        return false
    end
    self.abilityEnergy = self.abilityEnergy - cost
    self.dashTimer = Config.ABILITIES.DASH.durationSec
    local head = self.snake:getHead()
    self:pushEvent({
        type = "ability_dash",
        col = head and head.col or 1,
        row = head and head.row or 1,
    })
    return true
end

function Simulation:_triggerShockwaveAt(centerCol, centerRow, radius, isFree)
    local destroyed = self.dynamicMap:destroyBreakablesInRadius(centerCol, centerRow, radius)
    if #destroyed > 0 then
        self.breakablesDestroyed = self.breakablesDestroyed + #destroyed
        self.score = self.score + (#destroyed * Config.DYNAMIC_MAP.BREAKABLE_POINTS)
    end
    self.dynamicMap:disableLasers(3.0)

    local killedRivals = 0
    for i = #self.rivals, 1, -1 do
        local rival = self.rivals[i]
        if rival.alive and rival:isWithinRadius(centerCol, centerRow, radius) then
            self:_killRival(i, "shockwave")
            killedRivals = killedRivals + 1
        end
    end

    local bossHit = false
    if self.boss and self.boss.alive then
        local bHead = self.boss:getHead()
        local dist = math.max(math.abs(bHead.col - centerCol), math.abs(bHead.row - centerRow))
        if dist <= radius + 2 then
            bossHit = true
            self:_damageBoss(Config.ABILITIES.SHOCKWAVE.bossDamage, bHead.col, bHead.row)
        end
    end

    self:pushEvent({
        type = "ability_shockwave",
        col = centerCol,
        row = centerRow,
        radius = radius,
        destroyedCount = #destroyed,
        killedRivals = killedRivals,
        bossHit = bossHit,
        isFree = isFree and true or false,
    })
end

function Simulation:activateShockwave()
    if self.isGameOver or self.mode == "classic" then
        return false
    end
    local cost = self:getShockwaveCost()
    if self.abilityEnergy < cost then
        return false
    end
    self.abilityEnergy = self.abilityEnergy - cost
    local head = self.snake:getHead()
    if head then
        self:_triggerShockwaveAt(head.col, head.row, Config.ABILITIES.SHOCKWAVE.radius, false)
    end
    return true
end

function Simulation:selectCard(cardId)
    if not self.pendingCardDraft then
        return false
    end
    local valid = false
    for _, c in ipairs(self.pendingCardDraft) do
        if c.id == cardId then
            valid = true
            break
        end
    end
    if not valid then
        return false
    end

    self.ownedCards[cardId] = (self.ownedCards[cardId] or 0) + 1
    self.cardsChosen = self.cardsChosen + 1
    self.pendingCardDraft = nil

    if cardId == "iron_scales" then
        self.shieldActive = true
    end

    self:pushEvent({
        type = "card_selected",
        id = cardId,
        stacks = self.ownedCards[cardId],
    })
    return true
end

function Simulation:_spawnRival()
    local spawnPoints = {
        { col = 4, row = 3, dir = "right" },
        { col = self.board.cols - 3, row = self.board.rows - 2, dir = "left" },
        { col = 4, row = self.board.rows - 2, dir = "right" },
    }
    for _, sp in ipairs(spawnPoints) do
        if self.board:isInBounds(sp.col, sp.row)
            and not self.board:hasObstacle(sp.col, sp.row)
            and not self.board:hasSnake(sp.col, sp.row)
            and not self.dynamicMap:hasBreakable(sp.col, sp.row)
            and not self.dynamicMap:isInStorm(sp.col, sp.row)
        then
            local rival = AiSnake.new({
                id = #self.rivals + 1,
                col = sp.col,
                row = sp.row,
                direction = sp.dir,
            })
            self.rivals[#self.rivals + 1] = rival
            return rival
        end
    end
    return nil
end

function Simulation:_killRival(index, cause)
    local rival = self.rivals[index]
    if not rival then
        return
    end
    rival.alive = false
    local head = rival:getHead()
    table.remove(self.rivals, index)
    self.rivalsDefeated = self.rivalsDefeated + 1
    self.rivalRespawnTimer = Config.AI_RIVAL.RESPAWN_DELAY_SEC
    self.score = self.score + Config.AI_RIVAL.KILL_POINTS
    self:addEnergy(Config.ABILITIES.RIVAL_KILL_ENERGY)

    -- Patlayan rakip 2 bonus yem bırakır
    for i = 1, math.min(2, #rival.segments) do
        local seg = rival.segments[i]
        if self.board:isInBounds(seg.col, seg.row)
            and not self.board:hasObstacle(seg.col, seg.row)
            and not self.board:hasSnake(seg.col, seg.row)
        then
            self.extraFoods[#self.extraFoods + 1] = {
                col = seg.col,
                row = seg.row,
                remainingSec = 8.0,
                points = 15,
            }
        end
    end

    self:pushEvent({
        type = "rival_killed",
        cause = cause or "intercept",
        col = head and head.col or 1,
        row = head and head.row or 1,
        points = Config.AI_RIVAL.KILL_POINTS,
    })
end

function Simulation:_damageBoss(amount, col, row)
    if not self.boss or not self.boss.alive then
        return
    end
    local defeated = self.boss:damage(amount)
    self:pushEvent({
        type = "boss_hit",
        damage = amount,
        hp = self.boss.hp,
        maxHp = self.boss.maxHp,
        defeated = defeated,
        col = col,
        row = row,
    })
    if defeated then
        self.bossDefeated = true
        self.score = self.score + Config.BOSS.DEFEAT_POINTS
        if self:isCampaignMode() then
            self:triggerGameOver("level_clear", col, row, true)
        end
    end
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
    local mult = self.powerups:getSpeedMultiplier()
    if self.dashTimer > 0 then
        mult = mult * Config.ABILITIES.DASH.speedMultiplier
    elseif self.speedPadTimer > 0 then
        mult = mult * Config.DYNAMIC_MAP.SPEED_PAD_MULTIPLIER
    elseif self.iceTimer > 0 then
        mult = mult * Config.DYNAMIC_MAP.ICE_SLIDE_MULTIPLIER
    end
    return baseSpeed * mult
end

function Simulation:getTickDuration()
    return 1.0 / self:getCellsPerSecond()
end

function Simulation:enqueueDirection(dir)
    if self.isGameOver then
        return false
    end
    if self:isControlsInverted() then
        dir = Snake.getOppositeDirection(dir)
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
        self.comboTimer = Config.SCORING.COMBO_WINDOW_SEC + Cards.getComboWindowBonus(self.ownedCards)
        if self.comboMultiplier > self.maxComboReached then
            self.maxComboReached = self.comboMultiplier
        end
    else
        self.comboMultiplier = 1
        self.comboTimer = 0
    end

    local cardMult = Cards.getScoreMultiplier(self.ownedCards)
    local earned = math.floor(basePoints * self.comboMultiplier * self.powerups:getScoreMultiplier() * cardMult + 0.5)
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
    self:addEnergy(Config.ABILITIES.FOOD_ENERGY + Cards.getFoodEnergyBonus(self.ownedCards))

    -- Bomba Kuyruk kartı: her 6 yemde kuyrukta otomatik şok dalgası
    if Cards.hasBombTail(self.ownedCards) then
        self.bombTailCounter = self.bombTailCounter + 1
        if self.bombTailCounter >= 6 then
            self.bombTailCounter = 0
            local tail = self.snake:getTail()
            if tail then
                self:_triggerShockwaveAt(tail.col, tail.row, 2, true)
            end
        end
    end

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

    -- Bölüm modu hedef kontrolü (Boss canlıysa hedef Boss'u yenmektir)
    if self:isCampaignMode() and self.campaignTargetFood and not (self.boss and self.boss.alive) and self.standardFoodEaten >= self.campaignTargetFood then
        self:triggerGameOver("level_clear", col, row, true)
        return true
    end

    -- Roguelite Seviye Atlama Kart Seçimi
    local cardsAllowed = self.cardsOverride
    if cardsAllowed == nil then
        cardsAllowed = (self.mode ~= "classic" and self.mode ~= "zen")
    end
    if cardsAllowed and self.pendingCardDraft == nil
        and self.standardFoodEaten > 0
        and (self.standardFoodEaten % Config.CARDS.FOOD_PER_LEVEL_UP == 0)
    then
        local draft = Cards.pickDraft(self.rng, self.ownedCards, Config.CARDS.DRAFT_SIZE)
        if #draft > 0 then
            self.pendingCardDraft = draft
            self:pushEvent({
                type = "level_up",
                draft = draft,
            })
        end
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
        local effectiveThreshold = math.max(2, self.nextBonusThreshold - Cards.getBonusSpawnReduction(self.ownedCards))
        if self.foodSinceBonus >= effectiveThreshold and self.bonusItem == nil then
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
    self:addEnergy(Config.ABILITIES.GOLDEN_ENERGY + Cards.getFoodEnergyBonus(self.ownedCards))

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
    local activeRadius = self.powerups:isActive("magnet")
        and ((Config.POWERUPS.ITEMS.magnet and Config.POWERUPS.ITEMS.magnet.radius) or 2)
        or 0
    local passiveRadius = Cards.getPassiveMagnetRadius(self.ownedCards)
    local radius = math.max(activeRadius, passiveRadius)
    if radius <= 0 or self.isGameOver then
        return
    end
    local head = self.snake:getHead()
    if not head then
        return
    end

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
    local baseInvuln = (Config.POWERUPS.ITEMS.shield and Config.POWERUPS.ITEMS.shield.invulnDurationSec) or 1.0
    self.shieldInvulnTimer = baseInvuln + Cards.getShieldInvulnBonus(self.ownedCards)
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

    -- Kırılabilir blok kontrolü (Dash veya Fire Breath ile kırılır!)
    if self.dynamicMap:hasBreakable(nextCol, nextRow) then
        if self:isDashing() or Cards.hasAutoBreak(self.ownedCards) then
            self.dynamicMap:destroyBreakable(nextCol, nextRow)
            self.breakablesDestroyed = self.breakablesDestroyed + 1
            self.score = self.score + Config.DYNAMIC_MAP.BREAKABLE_POINTS
            self:pushEvent({
                type = "breakable_destroyed",
                col = nextCol,
                row = nextRow,
                points = Config.DYNAMIC_MAP.BREAKABLE_POINTS,
            })
        elseif not collisionProtected then
            if self.shieldActive then
                self:_consumeShield("breakable", nextCol, nextRow)
                self.dynamicMap:destroyBreakable(nextCol, nextRow)
                collisionProtected = true
            else
                self:triggerGameOver("obstacle", nextCol, nextRow, false)
                return false
            end
        end
    end

    -- Aktif lazer veya fırtına alanı kontrolü
    if not collisionProtected and not self:isDashing() then
        if self.dynamicMap:isActiveLaser(nextCol, nextRow) or (self.boss and self.boss:isBeamCell(nextCol, nextRow)) then
            if self.shieldActive then
                self:_consumeShield("laser", nextCol, nextRow)
                collisionProtected = true
            else
                self:triggerGameOver("laser", nextCol, nextRow, false)
                return false
            end
        elseif self.dynamicMap:isInStorm(nextCol, nextRow) then
            if self.shieldActive then
                self:_consumeShield("storm", nextCol, nextRow)
                collisionProtected = true
            else
                self:triggerGameOver("storm", nextCol, nextRow, false)
                return false
            end
        end
    end

    -- Rakip AI yılan çarpışma kontrolü (Dash ile çarparak patlatabilir!)
    for i = #self.rivals, 1, -1 do
        local rival = self.rivals[i]
        if rival.alive and rival:occupies(nextCol, nextRow) then
            if self:isDashing() then
                self:_killRival(i, "dash")
            elseif not collisionProtected then
                if self.shieldActive then
                    self:_consumeShield("rival", nextCol, nextRow)
                    self:_killRival(i, "shield")
                    collisionProtected = true
                else
                    self:triggerGameOver("rival", nextCol, nextRow, false)
                    return false
                end
            end
        end
    end

    -- Boss gövde çarpışması (Dash ile Boss'a vurulabilir!)
    if self.boss and self.boss.alive and self.boss:occupies(nextCol, nextRow) then
        if self:isDashing() then
            self:_damageBoss(1, nextCol, nextRow)
        elseif not collisionProtected then
            if self.shieldActive then
                self:_consumeShield("boss", nextCol, nextRow)
                collisionProtected = true
            else
                self:triggerGameOver("boss", nextCol, nextRow, false)
                return false
            end
        end
    end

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
        local pmStacks = Cards.getPortalMasterStacks(self.ownedCards)
        if pmStacks > 0 then
            self.score = self.score + (25 * pmStacks)
            self:addEnergy(20 * pmStacks)
        end
        self:pushEvent({
            type = "teleport",
            fromCol = teleportFromCol,
            fromRow = teleportFromRow,
            toCol = nextCol,
            toRow = nextRow,
            portalId = teleportPortalId,
        })
    end

    -- Hız Bandı ve Kaygan Buz zemini tepkileri
    if self.dynamicMap:isSpeedPad(nextCol, nextRow) then
        self.speedPadTimer = Config.DYNAMIC_MAP.SPEED_PAD_DURATION_SEC
        self.score = self.score + Config.DYNAMIC_MAP.SPEED_PAD_BONUS_POINTS
        self:pushEvent({
            type = "speed_pad",
            col = nextCol,
            row = nextRow,
            points = Config.DYNAMIC_MAP.SPEED_PAD_BONUS_POINTS,
        })
    elseif self.dynamicMap:isIceTile(nextCol, nextRow) then
        self.iceTimer = 0.35
    end

    -- Frenzy / Rakip düşen ekstra yem kontrolü
    for i = #self.extraFoods, 1, -1 do
        local ef = self.extraFoods[i]
        if ef.col == nextCol and ef.row == nextRow then
            table.remove(self.extraFoods, i)
            self.snake:addGrowth(1)
            local pts, cmb = self:awardFoodScore(ef.points or 15)
            self:addEnergy(12)
            self:pushEvent({
                type = "eat_food",
                col = nextCol,
                row = nextRow,
                points = pts,
                combo = cmb,
                isGolden = false,
                isExtra = true,
            })
        end
    end

    -- Boss Enerji Çekirdeği toplama (Boss'a hasar verir!)
    if self.boss and self.boss.alive and self.boss.energyCore
        and self.boss.energyCore.col == nextCol and self.boss.energyCore.row == nextRow
    then
        self.boss.energyCore = nil
        self:addEnergy(25)
        self:_damageBoss(Config.BOSS.CORE_DAMAGE, nextCol, nextRow)
        if self.isGameOver then
            return true
        end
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
        elseif picked.id == "reverse_fruit" then
            self.powerupsCollected = self.powerupsCollected + 1
            self.reversesTriggered = self.reversesTriggered + 1
            local newDir = self.snake:reverse()
            local pts = self:awardFoodScore(Config.POWERUPS.ITEMS.reverse_fruit.points or 30)
            self:addEnergy(25)
            self:pushEvent({
                type = "reverse_snake",
                id = "reverse_fruit",
                col = nextCol,
                row = nextRow,
                newDirection = newDir,
                points = pts,
            })
        elseif picked.id == "frenzy_fruit" then
            self.powerupsCollected = self.powerupsCollected + 1
            local def = Config.POWERUPS.ITEMS.frenzy_fruit
            local pts = self:awardFoodScore(def.points or 25)
            self:addEnergy(20)
            local free = self.board:getFreeCells()
            local spawnedCount = 0
            local targetCount = def.spawnCount or 3
            while spawnedCount < targetCount and #free > 0 do
                local idx = self.rng(1, #free)
                local cell = table.remove(free, idx)
                if not self.dynamicMap:hasBreakable(cell.col, cell.row) and not self.dynamicMap:isInStorm(cell.col, cell.row) then
                    self.extraFoods[#self.extraFoods + 1] = {
                        col = cell.col,
                        row = cell.row,
                        remainingSec = def.extraFoodLifetimeSec or 8.0,
                        points = 15,
                    }
                    spawnedCount = spawnedCount + 1
                end
            end
            self:pushEvent({
                type = "frenzy_start",
                id = "frenzy_fruit",
                col = nextCol,
                row = nextRow,
                points = pts,
                count = spawnedCount,
            })
        elseif picked.id == "poison_fruit" then
            self.powerupsCollected = self.powerupsCollected + 1
            local def = Config.POWERUPS.ITEMS.poison_fruit
            local pts = self:awardFoodScore(def.points or 60)
            self:addEnergy(def.energyBonus or 50)
            self.powerups:activate("poison_fruit", 1.0)
            self:pushEvent({
                type = "pickup_powerup",
                id = "poison_fruit",
                col = nextCol,
                row = nextRow,
                points = pts,
            })
        else
            self.powerupsCollected = self.powerupsCollected + 1
            self.powerups:activate(picked.id, Cards.getPowerupDurationMultiplier(self.ownedCards))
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

    -- AI Rakip Yılan adımları
    for i = #self.rivals, 1, -1 do
        local rival = self.rivals[i]
        local status, rc, rr = rival:step(self.board, self.dynamicMap, self.food)
        if status == "crashed_player" then
            self:_killRival(i, "intercept")
        elseif status == "crashed_wall" then
            table.remove(self.rivals, i)
            self.rivalRespawnTimer = Config.AI_RIVAL.RESPAWN_DELAY_SEC
        elseif status == "moved" and self.food and rc == self.food.col and rr == self.food.row then
            rival:addGrowth(1)
            if self.board:getCell(rc, rr) == Board.CELL.FOOD then
                self.board:setCell(rc, rr, Board.CELL.EMPTY)
            end
            self.food = self.foodSpawner:spawnStandard(self.board)
        end
    end

    -- Boss devriye adımı
    if self.boss and self.boss.alive and (self.tickCount % 2 == 0) then
        self.boss:stepPatrol()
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

    if self.dashTimer > 0 then
        self.dashTimer = math.max(0, self.dashTimer - dt)
    end
    if self.speedPadTimer > 0 then
        self.speedPadTimer = math.max(0, self.speedPadTimer - dt)
    end
    if self.iceTimer > 0 then
        self.iceTimer = math.max(0, self.iceTimer - dt)
    end

    -- Ekstra (Frenzy / Rakip) yem süreleri
    for i = #self.extraFoods, 1, -1 do
        local ef = self.extraFoods[i]
        ef.remainingSec = ef.remainingSec - dt
        if ef.remainingSec <= 0 then
            table.remove(self.extraFoods, i)
        end
    end

    -- Dinamik Harita güncellemesi (Lazer döngüleri + Fırtına daralması)
    local stormShrunk = self.dynamicMap:update(dt)
    if stormShrunk then
        self:pushEvent({
            type = "storm_shrink",
            level = self.dynamicMap.stormLevel,
        })
    end

    -- Rakip yeniden doğma sayacı
    if self.rivalRespawnTimer > 0 then
        self.rivalRespawnTimer = math.max(0, self.rivalRespawnTimer - dt)
        if self.rivalRespawnTimer == 0 then
            self:_spawnRival()
        end
    end

    -- Boss saldırı döngüsü
    if self.boss and self.boss.alive then
        local bEv = self.boss:update(dt, self.board, self.rng)
        if bEv then
            self:pushEvent({
                type = bEv,
                beamCol = self.boss.beamCol,
            })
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
        rivalsDefeated = self.rivalsDefeated,
        bossDefeated = self.bossDefeated,
        reversesTriggered = self.reversesTriggered,
        breakablesDestroyed = self.breakablesDestroyed,
        cardsChosen = self.cardsChosen,
        campaignLevel = self.campaignLevel,
        campaignCleared = self:isCampaignMode() and self.isWon and self.endReason == "level_clear",
        campaignRewardCoins = (self:isCampaignMode() and self.isWon and self.endReason == "level_clear") and self.campaignRewardCoins or 0,
        isWon = self.isWon,
        endReason = self.endReason,
    }
end

return Simulation
