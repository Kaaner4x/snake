-- Campaign Boss Savaşı: MECHA SERPENT (Saf Lua — LÖVE bağımsız)
-- Üst şeritte devriye gezer, uyarı veren lazer ışınları ateşler ve kırılabilir enerji çekirdekleri bırakır.

local Config = require("src.config")

local Boss = {}
Boss.__index = Boss

function Boss.new(cols, rows)
    cols = cols or Config.GRID.COLS
    rows = rows or Config.GRID.ROWS
    local centerCol = math.floor(cols / 2) + 1
    local row = 2
    local segments = {
        { col = centerCol,     row = row },
        { col = centerCol - 1, row = row },
        { col = centerCol - 2, row = row },
        { col = centerCol - 3, row = row },
    }
    return setmetatable({
        name = Config.BOSS.NAME,
        cols = cols,
        rows = rows,
        hp = Config.BOSS.MAX_HP,
        maxHp = Config.BOSS.MAX_HP,
        alive = true,
        segments = segments,
        dir = 1, -- 1: sağ, -1: sol
        attackState = "idle", -- "idle" | "warn" | "fire"
        attackTimer = Config.BOSS.IDLE_SEC,
        beamCol = centerCol,
        hitFlashTimer = 0,
        energyCore = nil,
    }, Boss)
end

function Boss:getHead()
    return self.segments[1]
end

function Boss:occupies(col, row)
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

function Boss:isBeamCell(col, row)
    if not self.alive or self.attackState ~= "fire" then
        return false
    end
    local head = self.segments[1]
    return col == self.beamCol and row > head.row and row <= self.rows
end

function Boss:isBeamWarningCell(col, row)
    if not self.alive or self.attackState ~= "warn" then
        return false
    end
    local head = self.segments[1]
    return col == self.beamCol and row > head.row and row <= self.rows
end

function Boss:damage(amount)
    if not self.alive then
        return false
    end
    self.hp = math.max(0, self.hp - (amount or 1))
    self.hitFlashTimer = 0.35
    if self.hp <= 0 then
        self.alive = false
        self.attackState = "idle"
        self.energyCore = nil
        return true -- defeated
    end
    return false
end

function Boss:spawnCore(board, rng)
    if not self.alive or self.energyCore then
        return nil
    end
    rng = rng or math.random
    local free = board:getFreeCells()
    local candidates = {}
    for i = 1, #free do
        local c = free[i]
        if c.row >= 5 and c.row <= self.rows - 2 and not self:occupies(c.col, c.row) then
            candidates[#candidates + 1] = c
        end
    end
    if #candidates == 0 then
        return nil
    end
    local picked = candidates[rng(1, #candidates)]
    self.energyCore = { col = picked.col, row = picked.row }
    return self.energyCore
end

function Boss:stepPatrol()
    if not self.alive then
        return
    end
    -- Lazer ateşlerken sabit dur
    if self.attackState == "fire" then
        return
    end

    local head = self.segments[1]
    local nextCol = head.col + self.dir
    if nextCol < 2 or nextCol > self.cols - 1 then
        self.dir = -self.dir
        nextCol = head.col + self.dir
    end

    for i = #self.segments, 2, -1 do
        self.segments[i].col = self.segments[i - 1].col
        self.segments[i].row = self.segments[i - 1].row
    end
    self.segments[1].col = nextCol
end

function Boss:update(dt, board, rng)
    if not self.alive then
        return nil
    end
    if self.hitFlashTimer > 0 then
        self.hitFlashTimer = math.max(0, self.hitFlashTimer - dt)
    end

    if not self.energyCore and board then
        self:spawnCore(board, rng)
    end

    self.attackTimer = self.attackTimer - dt
    if self.attackTimer <= 0 then
        if self.attackState == "idle" then
            self.attackState = "warn"
            self.attackTimer = Config.BOSS.WARN_SEC
            self.beamCol = self.segments[1].col
            return "boss_warn"
        elseif self.attackState == "warn" then
            self.attackState = "fire"
            self.attackTimer = Config.BOSS.FIRE_SEC
            return "boss_fire"
        else
            self.attackState = "idle"
            self.attackTimer = Config.BOSS.IDLE_SEC
            return "boss_idle"
        end
    end
    return nil
end

return Boss
