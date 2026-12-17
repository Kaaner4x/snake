-- Roguelite Seviye Atlama Kart Sistemi (Saf Lua — LÖVE bağımsız)
-- Her N standart yemde 3 rastgele kart sunulur; oyuncu build'ini şekillendirir.

local Config = require("src.config")

local Cards = {}

Cards.ORDER = {
    "fire_breath",
    "bomb_tail",
    "time_bender",
    "magnet_aura",
    "vampiric_energy",
    "iron_scales",
    "portal_master",
    "lucky_charm",
}

Cards.DEFS = {
    fire_breath = {
        id = "fire_breath",
        name = "FIRE BREATH",
        desc = "Abilities cost -30% energy & auto-smash breakables",
        color = Config.COLORS.ABILITY_DASH,
        maxStacks = 2,
    },
    bomb_tail = {
        id = "bomb_tail",
        name = "BOMB TAIL",
        desc = "Shockwave bursts from tail every 6 foods",
        color = Config.COLORS.FRUIT_FRENZY,
        maxStacks = 1,
    },
    time_bender = {
        id = "time_bender",
        name = "TIME BENDER",
        desc = "+2.0s combo window & +25% power-up duration",
        color = Config.COLORS.POWERUP_SLOW,
        maxStacks = 2,
    },
    magnet_aura = {
        id = "magnet_aura",
        name = "MAGNET AURA",
        desc = "Permanent +1 cell passive food magnet",
        color = Config.COLORS.POWERUP_MAGNET,
        maxStacks = 2,
    },
    vampiric_energy = {
        id = "vampiric_energy",
        name = "ENERGY SIPHON",
        desc = "+15 energy per food & +15% score bonus",
        color = Config.COLORS.ABILITY_BLAST,
        maxStacks = 3,
    },
    iron_scales = {
        id = "iron_scales",
        name = "IRON SCALES",
        desc = "Gain Shield now & +0.5s crash invulnerability",
        color = Config.COLORS.POWERUP_SHIELD,
        maxStacks = 3,
    },
    portal_master = {
        id = "portal_master",
        name = "PORTAL MASTER",
        desc = "Portals grant +25 pts & +20 ability energy",
        color = Config.COLORS.PORTAL_A,
        maxStacks = 2,
    },
    lucky_charm = {
        id = "lucky_charm",
        name = "LUCKY CHARM",
        desc = "Special fruits & power-ups spawn faster",
        color = Config.COLORS.FOOD_GOLDEN,
        maxStacks = 2,
    },
}

function Cards.get(id)
    return Cards.DEFS[id]
end

function Cards.pickDraft(rng, ownedCounts, count)
    rng = rng or math.random
    ownedCounts = ownedCounts or {}
    count = count or Config.CARDS.DRAFT_SIZE or 3

    local pool = {}
    for _, id in ipairs(Cards.ORDER) do
        local def = Cards.DEFS[id]
        local stacks = ownedCounts[id] or 0
        if def and stacks < (def.maxStacks or 1) then
            pool[#pool + 1] = def
        end
    end

    local draft = {}
    while #draft < count and #pool > 0 do
        local idx = rng(1, #pool)
        draft[#draft + 1] = table.remove(pool, idx)
    end
    return draft
end

function Cards.getAbilityCostMultiplier(owned)
    local stacks = (owned and owned.fire_breath) or 0
    return math.max(0.4, 1.0 - stacks * 0.30)
end

function Cards.hasAutoBreak(owned)
    return ((owned and owned.fire_breath) or 0) > 0
end

function Cards.hasBombTail(owned)
    return ((owned and owned.bomb_tail) or 0) > 0
end

function Cards.getComboWindowBonus(owned)
    local stacks = (owned and owned.time_bender) or 0
    return stacks * 2.0
end

function Cards.getPowerupDurationMultiplier(owned)
    local stacks = (owned and owned.time_bender) or 0
    return 1.0 + stacks * 0.25
end

function Cards.getPassiveMagnetRadius(owned)
    return (owned and owned.magnet_aura) or 0
end

function Cards.getFoodEnergyBonus(owned)
    local stacks = (owned and owned.vampiric_energy) or 0
    return stacks * 15
end

function Cards.getScoreMultiplier(owned)
    local stacks = (owned and owned.vampiric_energy) or 0
    return 1.0 + stacks * 0.15
end

function Cards.getShieldInvulnBonus(owned)
    local stacks = (owned and owned.iron_scales) or 0
    return stacks * 0.5
end

function Cards.getPortalMasterStacks(owned)
    return (owned and owned.portal_master) or 0
end

function Cards.getBonusSpawnReduction(owned)
    return (owned and owned.lucky_charm) or 0
end

return Cards
