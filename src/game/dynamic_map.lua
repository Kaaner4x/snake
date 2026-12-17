-- Dinamik Harita Mekanikleri (Saf Lua — LÖVE bağımsız)
-- Kırılabilir Bloklar, Hız Bantları, Kaygan Buz Zeminleri, Lazer Kapıları ve Daralan Fırtına Alanı

local Config = require("src.config")

local DynamicMap = {}
DynamicMap.__index = DynamicMap

local function cellKey(col, row)
    return row * 100 + col
end

local function isInSafeCorridor(col, row)
    return row == Config.SNAKE.SAFE_CORRIDOR_ROW
        and col >= Config.SNAKE.SAFE_CORRIDOR_MIN_COL
        and col <= Config.SNAKE.SAFE_CORRIDOR_MAX_COL
end

-- Harita kimliğine göre önceden doğrulanmış dinamik öğe düzenleri
local MAP_PRESETS = {
    open = {
        breakables = {
            { col = 5, row = 6 }, { col = 11, row = 6 },
            { col = 5, row = 16 }, { col = 11, row = 16 },
        },
        speedPads = {
            { col = 8, row = 5 }, { col = 8, row = 17 },
        },
        iceTiles = {
            { col = 3, row = 11 }, { col = 4, row = 11 },
            { col = 12, row = 11 }, { col = 13, row = 11 },
        },
        lasers = {},
    },
    box = {
        breakables = {
            { col = 8, row = 7 }, { col = 8, row = 15 },
            { col = 4, row = 11 }, { col = 12, row = 11 },
        },
        speedPads = {
            { col = 4, row = 6 }, { col = 12, row = 16 },
        },
        iceTiles = {
            { col = 11, row = 6 }, { col = 12, row = 6 },
            { col = 4, row = 16 }, { col = 5, row = 16 },
        },
        lasers = {
            { cells = { { col = 7, row = 5 }, { col = 8, row = 5 }, { col = 9, row = 5 } }, phaseOffset = 0 },
        },
    },
    corridors = {
        breakables = {
            { col = 8, row = 6 }, { col = 8, row = 16 },
            { col = 3, row = 11 }, { col = 13, row = 11 },
        },
        speedPads = {
            { col = 2, row = 7 }, { col = 14, row = 15 },
        },
        iceTiles = {
            { col = 7, row = 4 }, { col = 8, row = 4 }, { col = 9, row = 4 },
            { col = 7, row = 18 }, { col = 8, row = 18 }, { col = 9, row = 18 },
        },
        lasers = {
            { cells = { { col = 6, row = 8 }, { col = 7, row = 8 }, { col = 8, row = 8 } }, phaseOffset = 0 },
            { cells = { { col = 8, row = 14 }, { col = 9, row = 14 }, { col = 10, row = 14 } }, phaseOffset = 3.0 },
        },
    },
    cross = {
        breakables = {
            { col = 5, row = 8 }, { col = 11, row = 8 },
            { col = 5, row = 14 }, { col = 11, row = 14 },
        },
        speedPads = {
            { col = 4, row = 11 }, { col = 12, row = 11 },
        },
        iceTiles = {
            { col = 4, row = 5 }, { col = 5, row = 5 },
            { col = 11, row = 17 }, { col = 12, row = 17 },
        },
        lasers = {
            { cells = { { col = 6, row = 6 }, { col = 7, row = 6 } }, phaseOffset = 0 },
            { cells = { { col = 9, row = 16 }, { col = 10, row = 16 } }, phaseOffset = 2.5 },
        },
    },
}

function DynamicMap.new(cols, rows)
    local self = setmetatable({
        cols = cols or Config.GRID.COLS,
        rows = rows or Config.GRID.ROWS,
        breakables = {},
        speedPads = {},
        iceTiles = {},
        lasers = {},
        stormEnabled = false,
        stormLevel = 0,
        stormTimer = 0,
        stormWarning = false,
        elapsed = 0,
    }, DynamicMap)
    return self
end

function DynamicMap:clear()
    self.breakables = {}
    self.speedPads = {}
    self.iceTiles = {}
    self.lasers = {}
    self.stormEnabled = false
    self.stormLevel = 0
    self.stormTimer = 0
    self.stormWarning = false
    self.elapsed = 0
end

function DynamicMap:setup(board, mapId, opts)
    self:clear()
    opts = opts or {}
    self.cols = board.cols
    self.rows = board.rows

    if opts.enabled == false then
        return
    end
    if board.cols < 12 or board.rows < 15 then
        return
    end

    local preset = MAP_PRESETS[mapId] or MAP_PRESETS.open
    local includeHazards = (opts.hazardsEnabled ~= false)

    for _, pos in ipairs(preset.breakables) do
        if board:isInBounds(pos.col, pos.row)
            and not isInSafeCorridor(pos.col, pos.row)
            and not board:hasObstacle(pos.col, pos.row)
            and not board:hasSnake(pos.col, pos.row)
            and not board:isPortal(pos.col, pos.row)
        then
            self.breakables[cellKey(pos.col, pos.row)] = { col = pos.col, row = pos.row }
        end
    end

    for _, pos in ipairs(preset.speedPads) do
        if board:isInBounds(pos.col, pos.row)
            and not board:hasObstacle(pos.col, pos.row)
            and not board:isPortal(pos.col, pos.row)
        then
            self.speedPads[cellKey(pos.col, pos.row)] = { col = pos.col, row = pos.row }
        end
    end

    for _, pos in ipairs(preset.iceTiles) do
        if board:isInBounds(pos.col, pos.row)
            and not board:hasObstacle(pos.col, pos.row)
            and not board:isPortal(pos.col, pos.row)
        then
            self.iceTiles[cellKey(pos.col, pos.row)] = { col = pos.col, row = pos.row }
        end
    end

    if includeHazards then
        for _, ldef in ipairs(preset.lasers) do
            local validCells = {}
            for _, c in ipairs(ldef.cells) do
                if board:isInBounds(c.col, c.row)
                    and not isInSafeCorridor(c.col, c.row)
                    and not board:hasObstacle(c.col, c.row)
                    and not board:isPortal(c.col, c.row)
                then
                    validCells[#validCells + 1] = { col = c.col, row = c.row }
                end
            end
            if #validCells > 0 then
                self.lasers[#self.lasers + 1] = {
                    cells = validCells,
                    phaseOffset = ldef.phaseOffset or 0,
                    state = "off",
                    disabledTimer = 0,
                }
            end
        end
    end

    self.stormEnabled = (opts.stormEnabled == true) and includeHazards
    self.stormLevel = 0
    self.stormTimer = Config.DYNAMIC_MAP.STORM_INTERVAL_SEC
    self.stormWarning = false
end

function DynamicMap:hasBreakable(col, row)
    return self.breakables[cellKey(col, row)] ~= nil
end

function DynamicMap:destroyBreakable(col, row)
    local key = cellKey(col, row)
    if self.breakables[key] then
        self.breakables[key] = nil
        return true
    end
    return false
end

function DynamicMap:destroyBreakablesInRadius(centerCol, centerRow, radius)
    local destroyed = {}
    for key, pos in pairs(self.breakables) do
        local dist = math.max(math.abs(pos.col - centerCol), math.abs(pos.row - centerRow))
        if dist <= radius then
            destroyed[#destroyed + 1] = { col = pos.col, row = pos.row }
            self.breakables[key] = nil
        end
    end
    return destroyed
end

function DynamicMap:isSpeedPad(col, row)
    return self.speedPads[cellKey(col, row)] ~= nil
end

function DynamicMap:isIceTile(col, row)
    return self.iceTiles[cellKey(col, row)] ~= nil
end

function DynamicMap:disableLasers(durationSec)
    for _, laser in ipairs(self.lasers) do
        laser.disabledTimer = math.max(laser.disabledTimer or 0, durationSec or 3.0)
        laser.state = "off"
    end
end

function DynamicMap:isActiveLaser(col, row)
    for _, laser in ipairs(self.lasers) do
        if laser.state == "active" then
            for _, c in ipairs(laser.cells) do
                if c.col == col and c.row == row then
                    return true
                end
            end
        end
    end
    return false
end

function DynamicMap:isInStorm(col, row)
    if not self.stormEnabled or self.stormLevel <= 0 then
        return false
    end
    local s = self.stormLevel
    return col <= s or col > (self.cols - s) or row <= s or row > (self.rows - s)
end

function DynamicMap:isNextStormRing(col, row)
    if not self.stormEnabled or not self.stormWarning then
        return false
    end
    local nextS = self.stormLevel + 1
    if nextS > Config.DYNAMIC_MAP.STORM_MAX_SHRINK then
        return false
    end
    if self:isInStorm(col, row) then
        return false
    end
    return col <= nextS or col > (self.cols - nextS) or row <= nextS or row > (self.rows - nextS)
end

function DynamicMap:update(dt)
    if not dt or dt <= 0 then
        return false
    end
    self.elapsed = self.elapsed + dt

    local offSec = Config.DYNAMIC_MAP.LASER_OFF_SEC
    local warnSec = Config.DYNAMIC_MAP.LASER_WARN_SEC
    local activeSec = Config.DYNAMIC_MAP.LASER_ACTIVE_SEC
    local cycle = offSec + warnSec + activeSec

    for _, laser in ipairs(self.lasers) do
        if laser.disabledTimer and laser.disabledTimer > 0 then
            laser.disabledTimer = math.max(0, laser.disabledTimer - dt)
            laser.state = "off"
        else
            local t = (self.elapsed + (laser.phaseOffset or 0)) % cycle
            if t < offSec then
                laser.state = "off"
            elseif t < offSec + warnSec then
                laser.state = "warn"
            else
                laser.state = "active"
            end
        end
    end

    local stormShrunk = false
    if self.stormEnabled and self.stormLevel < Config.DYNAMIC_MAP.STORM_MAX_SHRINK then
        self.stormTimer = self.stormTimer - dt
        self.stormWarning = self.stormTimer <= Config.DYNAMIC_MAP.STORM_WARN_SEC
        if self.stormTimer <= 0 then
            self.stormLevel = self.stormLevel + 1
            self.stormTimer = Config.DYNAMIC_MAP.STORM_INTERVAL_SEC
            self.stormWarning = false
            stormShrunk = true
        end
    else
        self.stormWarning = false
    end

    return stormShrunk
end

return DynamicMap
