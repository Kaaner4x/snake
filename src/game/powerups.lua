-- Faz 4: Aktif Power-Up Süre Yöneticisi (Saf Lua — LÖVE bağımsız)
-- Aynı power-up tekrar alınırsa üst üste eklenmez, tam süresine yenilenir (refresh).

local Config = require("src.config")

local Powerups = {}
Powerups.__index = Powerups

function Powerups.new()
    return setmetatable({
        active = {},
    }, Powerups)
end

function Powerups:reset()
    self.active = {}
end

function Powerups:activate(id, durationMultiplier)
    local def = Config.POWERUPS.ITEMS[id]
    if not def or def.kind ~= "timed" or not def.durationSec then
        return false
    end
    local mult = (type(durationMultiplier) == "number" and durationMultiplier > 0) and durationMultiplier or 1.0
    self.active[id] = def.durationSec * mult
    return true
end

function Powerups:update(dt)
    local expired = {}
    if not dt or dt <= 0 then
        return expired
    end
    for _, id in ipairs(Config.POWERUPS.ITEM_ORDER) do
        local remaining = self.active[id]
        if remaining then
            local nextVal = remaining - dt
            if nextVal <= 0 then
                self.active[id] = nil
                expired[#expired + 1] = id
            else
                self.active[id] = nextVal
            end
        end
    end
    return expired
end

function Powerups:isActive(id)
    return self.active[id] ~= nil and self.active[id] > 0
end

function Powerups:hasAnyActive()
    for _, remaining in pairs(self.active) do
        if remaining and remaining > 0 then
            return true
        end
    end
    return false
end

function Powerups:getRemaining(id)
    return self.active[id] or 0
end

function Powerups:isWarning(id)
    local remaining = self.active[id]
    if not remaining or remaining <= 0 then
        return false
    end
    local def = Config.POWERUPS.ITEMS[id]
    local warningSec = (def and def.warningSec) or Config.POWERUPS.DEFAULT_WARNING_SEC
    return remaining <= warningSec
end

function Powerups:getActiveList()
    local list = {}
    for _, id in ipairs(Config.POWERUPS.ITEM_ORDER) do
        local remaining = self.active[id]
        if remaining and remaining > 0 then
            local def = Config.POWERUPS.ITEMS[id]
            local warningSec = (def and def.warningSec) or Config.POWERUPS.DEFAULT_WARNING_SEC
            list[#list + 1] = {
                id = id,
                remainingSec = remaining,
                durationSec = (def and def.durationSec) or remaining,
                warningSec = warningSec,
                isWarning = remaining <= warningSec,
            }
        end
    end
    return list
end

function Powerups:getSpeedMultiplier()
    if self:isActive("slow") then
        return Config.SPEED.SLOW_MULTIPLIER
    end
    return 1.0
end

function Powerups:getScoreMultiplier()
    if self:isActive("double_score") then
        return Config.SCORING.DOUBLE_SCORE_MULTIPLIER
    end
    return 1
end

return Powerups
