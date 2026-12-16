-- Başarımlar, Günlük Görevler, Altın Ödülleri ve Skin Yardımcıları (Saf Lua — LÖVE bağımsız)

local Config = require("src.config")

local Progression = {}

Progression.ACHIEVEMENTS = {
    {
        id = "first_bite",
        title = "FIRST BITE",
        desc = "Eat your first food",
        reward = 25,
        check = function(run, stats)
            return (stats.totalFoodEaten or 0) >= 1 or (run.totalFoodEaten or 0) >= 1
        end,
    },
    {
        id = "combo_x5",
        title = "COMBO MASTER",
        desc = "Reach x5 combo in a single game",
        reward = 50,
        check = function(run)
            return (run.maxCombo or 1) >= 5
        end,
    },
    {
        id = "ghost_walls_3",
        title = "GHOST WALKER",
        desc = "Pass through 3 walls in Ghost mode",
        reward = 60,
        check = function(run, stats)
            return (run.ghostWallWraps or 0) >= 3 or (stats.totalGhostWallWraps or 0) >= 3
        end,
    },
    {
        id = "corridors_500",
        title = "CORRIDOR KING",
        desc = "Score 500+ on Corridors map",
        reward = 80,
        check = function(run)
            return run.map == "corridors" and (run.score or 0) >= 500
        end,
    },
    {
        id = "portal_hopper",
        title = "PORTAL HOPPER",
        desc = "Teleport through portals 5 times",
        reward = 50,
        check = function(_, stats)
            return (stats.totalPortalsUsed or 0) >= 5
        end,
    },
    {
        id = "shield_saver",
        title = "SECOND CHANCE",
        desc = "Survive a crash with Shield",
        reward = 50,
        check = function(run, stats)
            return (run.shieldSaves or 0) >= 1 or (stats.totalShieldSaves or 0) >= 1
        end,
    },
    {
        id = "time_attack_300",
        title = "BEAT THE CLOCK",
        desc = "Score 300+ in Time Attack mode",
        reward = 75,
        check = function(run)
            return run.mode == "time_attack" and (run.score or 0) >= 300
        end,
    },
    {
        id = "campaign_lvl3",
        title = "CAMPAIGN HERO",
        desc = "Clear Campaign Level 3",
        reward = 100,
        check = function(run)
            return run.campaignCleared == true and (run.campaignLevel or 0) >= 3
        end,
    },
}

Progression.DAILY_QUEST_POOL = {
    {
        id = "dq_eat_15",
        title = "Eat 15 foods",
        metric = "totalFoodEaten",
        mode = "cumulative",
        target = 15,
        reward = 40,
    },
    {
        id = "dq_combo_3",
        title = "Reach x3 combo",
        metric = "maxCombo",
        mode = "max",
        target = 3,
        reward = 45,
    },
    {
        id = "dq_score_250",
        title = "Score 250 in one run",
        metric = "score",
        mode = "max",
        target = 250,
        reward = 55,
    },
    {
        id = "dq_powerups_2",
        title = "Collect 2 power-ups",
        metric = "powerupsCollected",
        mode = "cumulative",
        target = 2,
        reward = 40,
    },
    {
        id = "dq_portals_3",
        title = "Use portals 3 times",
        metric = "portalsUsed",
        mode = "cumulative",
        target = 3,
        reward = 45,
    },
    {
        id = "dq_length_12",
        title = "Reach snake length 12",
        metric = "maxLength",
        mode = "max",
        target = 12,
        reward = 50,
    },
}

local function hashDateKey(dateKey)
    local h = 5381
    for i = 1, #dateKey do
        h = (h * 33 + string.byte(dateKey, i)) % 2147483647
    end
    return h
end

function Progression.getTodayKey()
    if os and os.date then
        return os.date("%Y-%m-%d")
    end
    return "2026-01-01"
end

function Progression.generateDailyQuests(dateKey)
    dateKey = dateKey or Progression.getTodayKey()
    local pool = Progression.DAILY_QUEST_POOL
    local n = #pool
    local seed = hashDateKey(dateKey)

    local chosen = {}
    local used = {}
    local idx = (seed % n) + 1
    while #chosen < 3 and #chosen < n do
        if not used[idx] then
            used[idx] = true
            local def = pool[idx]
            chosen[#chosen + 1] = {
                id = def.id,
                title = def.title,
                metric = def.metric,
                mode = def.mode,
                target = def.target,
                progress = 0,
                completed = false,
                reward = def.reward,
            }
        end
        idx = ((idx + 1) % n) + 1
    end

    return {
        date = dateKey,
        quests = chosen,
    }
end

function Progression.ensureDailyQuests(saveData, dateKey)
    dateKey = dateKey or Progression.getTodayKey()
    if type(saveData.dailyQuests) ~= "table"
        or saveData.dailyQuests.date ~= dateKey
        or type(saveData.dailyQuests.quests) ~= "table"
        or #saveData.dailyQuests.quests == 0
    then
        saveData.dailyQuests = Progression.generateDailyQuests(dateKey)
    end
    return saveData.dailyQuests
end

function Progression.getSkin(skinId)
    if type(skinId) == "string" and Config.SKINS[skinId] then
        return Config.SKINS[skinId]
    end
    return Config.SKINS.classic
end

function Progression.getAllSkins()
    local list = {}
    for _, id in ipairs(Config.SKIN_ORDER) do
        list[#list + 1] = Config.SKINS[id]
    end
    return list
end

function Progression.isSkinUnlocked(saveData, skinId)
    if skinId == "classic" then
        return true
    end
    if type(saveData) ~= "table" or type(saveData.unlockedSkins) ~= "table" then
        return false
    end
    for _, id in ipairs(saveData.unlockedSkins) do
        if id == skinId then
            return true
        end
    end
    return false
end

function Progression.calculateScoreCoins(score)
    if type(score) ~= "number" or score <= 0 then
        return 0
    end
    return math.floor(score / 10)
end

-- Bir oyun sonu özetini işler: başarımları ve günlük görevleri günceller, kazanılan toplam altını döner.
function Progression.evaluateRun(saveData, run, dateKey)
    run = run or {}
    local stats = saveData.stats or {}
    local achievements = saveData.achievements or {}
    saveData.achievements = achievements

    local baseCoins = Progression.calculateScoreCoins(run.score or 0)
    local campaignCoins = run.campaignRewardCoins or 0
    local bonusCoins = 0
    local newAchievements = {}
    local completedQuests = {}

    -- Başarımlar
    for _, ach in ipairs(Progression.ACHIEVEMENTS) do
        if not achievements[ach.id] then
            if ach.check(run, stats) then
                achievements[ach.id] = true
                bonusCoins = bonusCoins + ach.reward
                newAchievements[#newAchievements + 1] = {
                    id = ach.id,
                    title = ach.title,
                    desc = ach.desc,
                    reward = ach.reward,
                }
            end
        end
    end

    -- Günlük Görevler
    local daily = Progression.ensureDailyQuests(saveData, dateKey)
    for _, q in ipairs(daily.quests) do
        if not q.completed then
            local val = run[q.metric] or 0
            if q.mode == "cumulative" then
                q.progress = math.min(q.target, (q.progress or 0) + val)
            else
                q.progress = math.min(q.target, math.max(q.progress or 0, val))
            end
            if q.progress >= q.target then
                q.completed = true
                bonusCoins = bonusCoins + (q.reward or 0)
                completedQuests[#completedQuests + 1] = {
                    id = q.id,
                    title = q.title,
                    reward = q.reward,
                }
            end
        end
    end

    local totalCoins = baseCoins + campaignCoins + bonusCoins
    return {
        baseCoins = baseCoins,
        campaignCoins = campaignCoins,
        bonusCoins = bonusCoins,
        coinsEarned = totalCoins,
        newAchievements = newAchievements,
        completedQuests = completedQuests,
    }
end

return Progression
