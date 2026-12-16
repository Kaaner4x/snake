-- Faz 3: Dayanıklı Kalıcı Kayıt Sistemi (SaveManager)
-- Saf Lua JSON serileştirme + pcall + şema doğrulama (bozuk dosyada çökmez)

local Config = require("src.config")
local Progression = require("src.game.progression")
local Levels = require("src.game.levels")

local SaveManager = {}
SaveManager.__index = SaveManager

SaveManager.SAVE_VERSION = 1
SaveManager.DEFAULT_FILENAME = "save_data.json"

local MAX_JSON_DEPTH = 32

-- ---------------------------------------------------------------------------
-- Küçük, güvenli, sıfır bağımlılıklı saf Lua JSON kodlayıcı / çözücü
-- ---------------------------------------------------------------------------

local ESCAPE_MAP = {
    ["\\"] = "\\\\",
    ["\""] = "\\\"",
    ["\b"] = "\\b",
    ["\f"] = "\\f",
    ["\n"] = "\\n",
    ["\r"] = "\\r",
    ["\t"] = "\\t",
}

local UNESCAPE_MAP = {
    ["\\"] = "\\",
    ["\""] = "\"",
    ["/"] = "/",
    ["b"] = "\b",
    ["f"] = "\f",
    ["n"] = "\n",
    ["r"] = "\r",
    ["t"] = "\t",
}

local function isArray(tbl)
    local count = 0
    local maxIndex = 0
    for k, _ in pairs(tbl) do
        if type(k) ~= "number" or k <= 0 or math.floor(k) ~= k then
            return false, 0
        end
        count = count + 1
        if k > maxIndex then
            maxIndex = k
        end
    end
    return count == maxIndex and count > 0, count
end

local function encodeString(str)
    return "\"" .. str:gsub("[%z\1-\31\\\"]", function(ch)
        return ESCAPE_MAP[ch] or string.format("\\u%04x", string.byte(ch))
    end) .. "\""
end

local function encodeValue(val, depth)
    if depth > MAX_JSON_DEPTH then
        error("JSON max depth exceeded")
    end

    local t = type(val)
    if t == "nil" then
        return "null"
    elseif t == "boolean" then
        return val and "true" or "false"
    elseif t == "number" then
        if val ~= val or val == math.huge or val == -math.huge then
            error("Cannot encode non-finite number")
        end
        return tostring(val)
    elseif t == "string" then
        return encodeString(val)
    elseif t == "table" then
        local arr, arrLen = isArray(val)
        if arr then
            local parts = {}
            for i = 1, arrLen do
                parts[i] = encodeValue(val[i], depth + 1)
            end
            return "[" .. table.concat(parts, ",") .. "]"
        else
            local keys = {}
            for k, _ in pairs(val) do
                if type(k) == "string" then
                    keys[#keys + 1] = k
                end
            end
            table.sort(keys)
            local parts = {}
            for i = 1, #keys do
                local k = keys[i]
                parts[i] = encodeString(k) .. ":" .. encodeValue(val[k], depth + 1)
            end
            return "{" .. table.concat(parts, ",") .. "}"
        end
    else
        error("Unsupported JSON value type: " .. t)
    end
end

local function decodeJson(str)
    if type(str) ~= "string" then
        error("JSON input must be a string")
    end

    local len = #str
    local pos = 1

    local function skipWs()
        while pos <= len do
            local b = string.byte(str, pos)
            if b == 32 or b == 9 or b == 10 or b == 13 then
                pos = pos + 1
            else
                break
            end
        end
    end

    local parseValue

    local function codepointToUtf8(cp)
        if cp <= 0x7F then
            return string.char(cp)
        elseif cp <= 0x7FF then
            return string.char(
                0xC0 + math.floor(cp / 0x40),
                0x80 + (cp % 0x40)
            )
        elseif cp <= 0xFFFF then
            return string.char(
                0xE0 + math.floor(cp / 0x1000),
                0x80 + (math.floor(cp / 0x40) % 0x40),
                0x80 + (cp % 0x40)
            )
        elseif cp <= 0x10FFFF then
            return string.char(
                0xF0 + math.floor(cp / 0x40000),
                0x80 + (math.floor(cp / 0x1000) % 0x40),
                0x80 + (math.floor(cp / 0x40) % 0x40),
                0x80 + (cp % 0x40)
            )
        end
        error("Invalid Unicode codepoint: " .. tostring(cp))
    end

    local function parseHex4()
        local hex = string.sub(str, pos, pos + 3)
        if #hex ~= 4 or not string.match(hex, "^%x%x%x%x$") then
            error("Invalid \\uXXXX escape at position " .. pos)
        end
        pos = pos + 4
        return tonumber(hex, 16)
    end

    local function parseString()
        pos = pos + 1 -- opening quote
        local chunks = {}
        while pos <= len do
            local ch = string.sub(str, pos, pos)
            if ch == "\"" then
                pos = pos + 1
                return table.concat(chunks)
            elseif ch == "\\" then
                pos = pos + 1
                if pos > len then
                    error("Unterminated escape sequence")
                end
                local esc = string.sub(str, pos, pos)
                local mapped = UNESCAPE_MAP[esc]
                if mapped then
                    chunks[#chunks + 1] = mapped
                    pos = pos + 1
                elseif esc == "u" then
                    pos = pos + 1
                    local cp = parseHex4()
                    if cp >= 0xD800 and cp <= 0xDBFF then
                        -- High surrogate: must be followed by low surrogate \uDC00..\uDFFF
                        if string.sub(str, pos, pos + 1) ~= "\\u" then
                            error("Unpaired high surrogate at position " .. pos)
                        end
                        pos = pos + 2
                        local low = parseHex4()
                        if low < 0xDC00 or low > 0xDFFF then
                            error("Invalid low surrogate at position " .. pos)
                        end
                        cp = 0x10000 + (cp - 0xD800) * 0x400 + (low - 0xDC00)
                    elseif cp >= 0xDC00 and cp <= 0xDFFF then
                        error("Unexpected low surrogate at position " .. pos)
                    end
                    chunks[#chunks + 1] = codepointToUtf8(cp)
                else
                    error("Unsupported escape sequence: \\" .. esc)
                end
            elseif string.byte(ch) < 32 then
                error("Unescaped control character in string")
            else
                chunks[#chunks + 1] = ch
                pos = pos + 1
            end
        end
        error("Unterminated string")
    end

    local function parseNumber()
        local startPos = pos
        local p = pos

        if string.sub(str, p, p) == "-" then
            p = p + 1
        end

        local firstDigit = string.sub(str, p, p)
        if firstDigit == "0" then
            p = p + 1
            local nextCh = string.sub(str, p, p)
            if nextCh ~= "" and string.byte(nextCh) >= 48 and string.byte(nextCh) <= 57 then
                error("Leading zeros not allowed in JSON number at position " .. startPos)
            end
        elseif firstDigit ~= "" and string.byte(firstDigit) >= 49 and string.byte(firstDigit) <= 57 then
            while p <= len do
                local b = string.byte(str, p)
                if b >= 48 and b <= 57 then
                    p = p + 1
                else
                    break
                end
            end
        else
            error("Invalid number at position " .. startPos)
        end

        if string.sub(str, p, p) == "." then
            p = p + 1
            local fracStart = p
            while p <= len do
                local b = string.byte(str, p)
                if b >= 48 and b <= 57 then
                    p = p + 1
                else
                    break
                end
            end
            if p == fracStart then
                error("Missing fractional digits in number at position " .. startPos)
            end
        end

        local expCh = string.sub(str, p, p)
        if expCh == "e" or expCh == "E" then
            p = p + 1
            local signCh = string.sub(str, p, p)
            if signCh == "+" or signCh == "-" then
                p = p + 1
            end
            local expStart = p
            while p <= len do
                local b = string.byte(str, p)
                if b >= 48 and b <= 57 then
                    p = p + 1
                else
                    break
                end
            end
            if p == expStart then
                error("Missing exponent digits in number at position " .. startPos)
            end
        end

        local rawNum = string.sub(str, startPos, p - 1)
        local num = tonumber(rawNum)
        if not num then
            error("Malformed number at position " .. startPos)
        end
        pos = p
        return num
    end

    local function parseArray(depth)
        pos = pos + 1 -- '['
        skipWs()
        local arr = {}
        if string.sub(str, pos, pos) == "]" then
            pos = pos + 1
            return arr
        end
        while true do
            arr[#arr + 1] = parseValue(depth + 1)
            skipWs()
            local ch = string.sub(str, pos, pos)
            if ch == "]" then
                pos = pos + 1
                return arr
            elseif ch == "," then
                pos = pos + 1
                skipWs()
            else
                error("Expected ',' or ']' in array at position " .. pos)
            end
        end
    end

    local function parseObject(depth)
        pos = pos + 1 -- '{'
        skipWs()
        local obj = {}
        if string.sub(str, pos, pos) == "}" then
            pos = pos + 1
            return obj
        end
        while true do
            if string.sub(str, pos, pos) ~= "\"" then
                error("Expected string key in object at position " .. pos)
            end
            local key = parseString()
            skipWs()
            if string.sub(str, pos, pos) ~= ":" then
                error("Expected ':' after key at position " .. pos)
            end
            pos = pos + 1
            skipWs()
            obj[key] = parseValue(depth + 1)
            skipWs()
            local ch = string.sub(str, pos, pos)
            if ch == "}" then
                pos = pos + 1
                return obj
            elseif ch == "," then
                pos = pos + 1
                skipWs()
            else
                error("Expected ',' or '}' in object at position " .. pos)
            end
        end
    end

    parseValue = function(depth)
        if depth > MAX_JSON_DEPTH then
            error("JSON max depth exceeded")
        end
        skipWs()
        if pos > len then
            error("Unexpected end of JSON input")
        end
        local ch = string.sub(str, pos, pos)
        if ch == "\"" then
            return parseString()
        elseif ch == "{" then
            return parseObject(depth)
        elseif ch == "[" then
            return parseArray(depth)
        elseif ch == "t" and string.sub(str, pos, pos + 3) == "true" then
            pos = pos + 4
            return true
        elseif ch == "f" and string.sub(str, pos, pos + 4) == "false" then
            pos = pos + 5
            return false
        elseif ch == "n" and string.sub(str, pos, pos + 3) == "null" then
            pos = pos + 4
            return nil
        elseif ch == "-" or (string.byte(ch) >= 48 and string.byte(ch) <= 57) then
            return parseNumber()
        else
            error("Unexpected token at position " .. pos)
        end
    end

    local result = parseValue(1)
    skipWs()
    if pos <= len then
        error("Trailing characters at position " .. pos)
    end
    return result
end

-- ---------------------------------------------------------------------------
-- Şema ve Doğrulama
-- ---------------------------------------------------------------------------

local VALID_CONTROL_MODES = {}
for _, mode in ipairs(Config.CONTROLS.MODES) do
    VALID_CONTROL_MODES[mode] = true
end

local VALID_MAPS = {}
for _, mapId in ipairs(Config.MAPS) do
    VALID_MAPS[mapId] = true
end

function SaveManager.defaultData()
    return {
        saveVersion = SaveManager.SAVE_VERSION,
        highScores = {
            classic = 0,
            arcade = 0,
            time_attack = 0,
            zen = 0,
            campaign = 0,
        },
        coins = 0,
        campaignUnlockedLevel = 1,
        stats = {
            totalGames = 0,
            totalFoodEaten = 0,
            totalGoldenEaten = 0,
            longestSnake = Config.SNAKE.INITIAL_LENGTH,
            highestCombo = 1,
            totalPortalsUsed = 0,
            totalGhostWallWraps = 0,
            totalShieldSaves = 0,
            totalScore = 0,
        },
        leaderboards = {},
        achievements = {},
        dailyQuests = Progression.generateDailyQuests(),
        settings = {
            sfx = true,
            music = true,
            vibration = true,
            controlMode = Config.CONTROLS.DEFAULT_MODE,
            selectedMode = Config.DEFAULT_MODE,
            selectedMap = "open",
            selectedSkin = "classic",
        },
        unlockedSkins = { "classic" },
    }
end

local function isValidNonNegativeNumber(v)
    return type(v) == "number" and v == v and v >= 0 and v < math.huge
end

function SaveManager.sanitize(raw)
    local clean = SaveManager.defaultData()
    if type(raw) ~= "table" then
        return clean
    end

    if type(raw.highScores) == "table" then
        for modeId, _ in pairs(clean.highScores) do
            local score = raw.highScores[modeId]
            if isValidNonNegativeNumber(score) then
                clean.highScores[modeId] = math.floor(score)
            end
        end
    end

    if isValidNonNegativeNumber(raw.coins) then
        clean.coins = math.floor(raw.coins)
    end

    if isValidNonNegativeNumber(raw.campaignUnlockedLevel) then
        local maxLvl = Levels.getCampaignCount()
        clean.campaignUnlockedLevel = math.max(1, math.min(maxLvl, math.floor(raw.campaignUnlockedLevel)))
    end

    if type(raw.stats) == "table" then
        for k, _ in pairs(clean.stats) do
            local v = raw.stats[k]
            if isValidNonNegativeNumber(v) then
                clean.stats[k] = math.floor(v)
            end
        end
        if clean.stats.longestSnake < Config.SNAKE.INITIAL_LENGTH then
            clean.stats.longestSnake = Config.SNAKE.INITIAL_LENGTH
        end
        if clean.stats.highestCombo < 1 then
            clean.stats.highestCombo = 1
        end
    end

    if type(raw.leaderboards) == "table" then
        for key, list in pairs(raw.leaderboards) do
            if type(key) == "string" and #key > 0 and type(list) == "table" then
                local entries = {}
                for _, entry in ipairs(list) do
                    if type(entry) == "table" and isValidNonNegativeNumber(entry.score) then
                        entries[#entries + 1] = {
                            score = math.floor(entry.score),
                            length = isValidNonNegativeNumber(entry.length) and math.floor(entry.length) or Config.SNAKE.INITIAL_LENGTH,
                            combo = isValidNonNegativeNumber(entry.combo) and math.max(1, math.floor(entry.combo)) or 1,
                        }
                    end
                end
                table.sort(entries, function(a, b) return a.score > b.score end)
                while #entries > 5 do
                    table.remove(entries)
                end
                if #entries > 0 then
                    clean.leaderboards[key] = entries
                end
            end
        end
    end

    if type(raw.achievements) == "table" then
        for id, unlocked in pairs(raw.achievements) do
            if type(id) == "string" and unlocked == true then
                clean.achievements[id] = true
            end
        end
    end

    if type(raw.dailyQuests) == "table"
        and type(raw.dailyQuests.date) == "string"
        and #raw.dailyQuests.date > 0
        and type(raw.dailyQuests.quests) == "table"
    then
        local sanitizedQuests = {}
        for _, q in ipairs(raw.dailyQuests.quests) do
            if type(q) == "table"
                and type(q.id) == "string"
                and type(q.title) == "string"
                and type(q.metric) == "string"
                and isValidNonNegativeNumber(q.target)
                and q.target > 0
            then
                local target = math.floor(q.target)
                local progress = isValidNonNegativeNumber(q.progress) and math.min(target, math.floor(q.progress)) or 0
                sanitizedQuests[#sanitizedQuests + 1] = {
                    id = q.id,
                    title = q.title,
                    metric = q.metric,
                    mode = (q.mode == "max") and "max" or "cumulative",
                    target = target,
                    progress = progress,
                    completed = (q.completed == true) or (progress >= target),
                    reward = isValidNonNegativeNumber(q.reward) and math.floor(q.reward) or 0,
                }
            end
        end
        if #sanitizedQuests > 0 then
            clean.dailyQuests = {
                date = raw.dailyQuests.date,
                quests = sanitizedQuests,
            }
        end
    end

    if type(raw.settings) == "table" then
        local s = raw.settings
        if type(s.sfx) == "boolean" then clean.settings.sfx = s.sfx end
        if type(s.music) == "boolean" then clean.settings.music = s.music end
        if type(s.vibration) == "boolean" then clean.settings.vibration = s.vibration end
        if type(s.controlMode) == "string" and VALID_CONTROL_MODES[s.controlMode] then
            clean.settings.controlMode = s.controlMode
        end
        if type(s.selectedMode) == "string" and Config.MODES[s.selectedMode] ~= nil then
            clean.settings.selectedMode = s.selectedMode
        end
        if type(s.selectedMap) == "string" and VALID_MAPS[s.selectedMap] then
            clean.settings.selectedMap = s.selectedMap
        end
        if type(s.selectedSkin) == "string" and #s.selectedSkin > 0 then
            clean.settings.selectedSkin = s.selectedSkin
        end
    end

    if type(raw.unlockedSkins) == "table" then
        local seen = { classic = true }
        local skins = { "classic" }
        for _, skinId in ipairs(raw.unlockedSkins) do
            if type(skinId) == "string" and #skinId > 0 and not seen[skinId] then
                seen[skinId] = true
                skins[#skins + 1] = skinId
            end
        end
        clean.unlockedSkins = skins
    end

    return clean
end

local function defaultStorage()
    return {
        read = function(path)
            if not (love and love.filesystem) then
                return nil, "love.filesystem unavailable"
            end
            if not love.filesystem.getInfo(path) then
                return nil, "not_found"
            end
            return love.filesystem.read(path)
        end,
        write = function(path, content)
            if not (love and love.filesystem) then
                return false, "love.filesystem unavailable"
            end
            return love.filesystem.write(path, content)
        end,
    }
end

function SaveManager.new(opts)
    opts = opts or {}
    return setmetatable({
        filename = opts.filename or SaveManager.DEFAULT_FILENAME,
        storage = opts.storage or defaultStorage(),
        data = SaveManager.defaultData(),
        lastError = nil,
    }, SaveManager)
end

function SaveManager:load()
    self.lastError = nil

    local okRead, content, readErr = pcall(self.storage.read, self.filename)
    if not okRead then
        self.lastError = tostring(content)
        self.data = SaveManager.defaultData()
        return self.data, false
    end

    if not content then
        if readErr and readErr ~= "not_found" then
            self.lastError = tostring(readErr)
        end
        self.data = SaveManager.defaultData()
        return self.data, false
    end

    local okDecode, decoded = pcall(decodeJson, content)
    if not okDecode or type(decoded) ~= "table" then
        self.lastError = okDecode and "root value is not an object" or tostring(decoded)
        self.data = SaveManager.defaultData()
        return self.data, false
    end

    self.data = SaveManager.sanitize(decoded)
    return self.data, true
end

function SaveManager:save()
    self.lastError = nil
    local sanitized = SaveManager.sanitize(self.data)
    self.data = sanitized

    local okEncode, encoded = pcall(encodeValue, sanitized, 1)
    if not okEncode then
        self.lastError = tostring(encoded)
        return false, self.lastError
    end

    local okWrite, writeResult, writeErr = pcall(self.storage.write, self.filename, encoded)
    if not okWrite or not writeResult then
        self.lastError = okWrite and tostring(writeErr or "write failed") or tostring(writeResult)
        return false, self.lastError
    end

    return true, nil
end

function SaveManager:getHighScore(modeId)
    modeId = modeId or Config.DEFAULT_MODE
    return (self.data.highScores and self.data.highScores[modeId]) or 0
end

function SaveManager:setHighScore(modeId, score)
    modeId = modeId or Config.DEFAULT_MODE
    if not self.data.highScores[modeId] then
        return false
    end
    if isValidNonNegativeNumber(score) and math.floor(score) > self.data.highScores[modeId] then
        self.data.highScores[modeId] = math.floor(score)
        return true
    end
    return false
end

function SaveManager:getSettings()
    return self.data.settings
end

function SaveManager:getCoins()
    return self.data.coins or 0
end

function SaveManager:addCoins(amount)
    if isValidNonNegativeNumber(amount) and amount > 0 then
        self.data.coins = (self.data.coins or 0) + math.floor(amount)
    end
    return self.data.coins
end

function SaveManager:spendCoins(amount)
    if not isValidNonNegativeNumber(amount) or amount <= 0 then
        return false
    end
    local cost = math.floor(amount)
    if (self.data.coins or 0) < cost then
        return false
    end
    self.data.coins = self.data.coins - cost
    return true
end

function SaveManager:isSkinUnlocked(skinId)
    return Progression.isSkinUnlocked(self.data, skinId)
end

function SaveManager:unlockSkin(skinId)
    local skin = Config.SKINS[skinId]
    if not skin then
        return false, "unknown_skin"
    end
    if self:isSkinUnlocked(skinId) then
        return true, nil
    end
    if not self:spendCoins(skin.cost) then
        return false, "insufficient_coins"
    end
    self.data.unlockedSkins[#self.data.unlockedSkins + 1] = skinId
    return true, nil
end

function SaveManager:getCampaignUnlockedLevel()
    return self.data.campaignUnlockedLevel or 1
end

function SaveManager:unlockCampaignLevel(levelNum)
    local maxLvl = Levels.getCampaignCount()
    local nextLvl = math.max(1, math.min(maxLvl, math.floor(levelNum or 1)))
    if nextLvl > (self.data.campaignUnlockedLevel or 1) then
        self.data.campaignUnlockedLevel = nextLvl
        return true
    end
    return false
end

function SaveManager:getStats()
    return self.data.stats
end

function SaveManager:getLeaderboard(modeId, mapId)
    local key = (modeId or Config.DEFAULT_MODE) .. ":" .. (mapId or "open")
    return (self.data.leaderboards and self.data.leaderboards[key]) or {}
end

function SaveManager:addLeaderboardEntry(modeId, mapId, score, length, combo)
    if not isValidNonNegativeNumber(score) or score <= 0 then
        return
    end
    local key = (modeId or Config.DEFAULT_MODE) .. ":" .. (mapId or "open")
    self.data.leaderboards = self.data.leaderboards or {}
    local list = self.data.leaderboards[key] or {}
    list[#list + 1] = {
        score = math.floor(score),
        length = math.max(Config.SNAKE.INITIAL_LENGTH, math.floor(length or Config.SNAKE.INITIAL_LENGTH)),
        combo = math.max(1, math.floor(combo or 1)),
    }
    table.sort(list, function(a, b) return a.score > b.score end)
    while #list > 5 do
        table.remove(list)
    end
    self.data.leaderboards[key] = list
end

function SaveManager:recordRunResult(run, dateKey)
    run = run or {}
    local mode = run.mode or Config.DEFAULT_MODE
    local map = run.map or "open"
    local score = math.max(0, math.floor(run.score or 0))

    local isNewRecord = self:setHighScore(mode, score)

    -- İstatistikler
    local stats = self.data.stats
    stats.totalGames = (stats.totalGames or 0) + 1
    stats.totalFoodEaten = (stats.totalFoodEaten or 0) + (run.totalFoodEaten or 0)
    stats.totalGoldenEaten = (stats.totalGoldenEaten or 0) + (run.goldenFoodEaten or 0)
    stats.totalPortalsUsed = (stats.totalPortalsUsed or 0) + (run.portalsUsed or 0)
    stats.totalGhostWallWraps = (stats.totalGhostWallWraps or 0) + (run.ghostWallWraps or 0)
    stats.totalShieldSaves = (stats.totalShieldSaves or 0) + (run.shieldSaves or 0)
    stats.totalScore = (stats.totalScore or 0) + score
    if (run.maxLength or 0) > (stats.longestSnake or 0) then
        stats.longestSnake = run.maxLength
    end
    if (run.maxCombo or 1) > (stats.highestCombo or 1) then
        stats.highestCombo = run.maxCombo
    end

    -- Top 5 Skor Tablosu
    self:addLeaderboardEntry(mode, map, score, run.maxLength, run.maxCombo)

    -- Bölüm modu ilerlemesi
    if run.campaignCleared and run.campaignLevel then
        self:unlockCampaignLevel(run.campaignLevel + 1)
    end

    -- Başarımlar, Günlük Görevler ve Altın
    local prog = Progression.evaluateRun(self.data, run, dateKey)
    self:addCoins(prog.coinsEarned)

    return {
        isNewRecord = isNewRecord,
        coinsEarned = prog.coinsEarned,
        baseCoins = prog.baseCoins,
        campaignCoins = prog.campaignCoins,
        bonusCoins = prog.bonusCoins,
        newAchievements = prog.newAchievements,
        completedQuests = prog.completedQuests,
    }
end

return SaveManager
