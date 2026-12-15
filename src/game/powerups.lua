-- Faz 3: Aktif Power-Up Süre Yöneticisi İskeleti (Saf Lua — LÖVE bağımsız)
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

function Powerups:activate(id)
    local def = Config.POWERUPS.ITEMS[id]
    if not def or def.kind ~= "timed" or not def.durationSec then
        return false
    end
    self.active[id] = def.durationSec
    return true
end

function Powerups:update(dt)
    if dt <= 0 then
        return
    end
    for id, remaining in pairs(self.active) do
        local nextVal = remaining - dt
        if nextVal <= 0 then
            self.active[id] = nil
        else
            self.active[id] = nextVal
        end
    end
end

function Powerups:isActive(id)
    return self.active[id] ~= nil and self.active[id] > 0
end

function Powerups:getRemaining(id)
    return self.active[id] or 0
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
