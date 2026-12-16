-- Faz 5: Ses, Müzik ve Dokunsal Titreşim Yöneticisi (AudioManager)
-- Harici .wav (static, havuzlu) ve .ogg (stream, döngüsel) dosyalarını yükler;
-- dosyalar eksikse yerleşik prosedürel ses sentezine zarifçe geri döner.

local AudioManager = {}
AudioManager.__index = AudioManager

AudioManager.SFX_POOL_SIZE = 6

local SAMPLE_RATE = 22050

local function clamp(x, lo, hi)
    if x < lo then return lo end
    if x > hi then return hi end
    return x
end

local function createToneSoundData(durationSec, generatorFn)
    local samples = math.max(1, math.floor(SAMPLE_RATE * durationSec))
    local soundData = love.sound.newSoundData(samples, SAMPLE_RATE, 16, 1)
    for i = 0, samples - 1 do
        local t = i / SAMPLE_RATE
        local progress = i / samples
        local sample = generatorFn(t, progress, durationSec)
        soundData:setSample(i, clamp(sample, -0.95, 0.95))
    end
    return soundData
end

local function buildProceduralSfx()
    local sfxData = {}

    -- Yem yeme: parlak yukarı kayan kısa blip
    sfxData.eat = createToneSoundData(0.09, function(t, p)
        local freq = 460 + 260 * p
        local env = (1 - p) * (1 - p)
        return math.sin(2 * math.pi * freq * t) * 0.35 * env
    end)

    -- Altın yem: iki notalı parlak çınlama
    sfxData.golden = createToneSoundData(0.24, function(t, p)
        local freq = (p < 0.45) and 660 or 990
        local env = math.sin(math.pi * math.min(1, p * 1.1)) * (1 - p * 0.4)
        local wave = math.sin(2 * math.pi * freq * t) * 0.28
            + math.sin(2 * math.pi * freq * 1.5 * t) * 0.12
        return wave * env
    end)

    -- Power-up alımı: yükselen 3 notalı arpej
    sfxData.powerup = createToneSoundData(0.26, function(t, p)
        local freq = (p < 0.33) and 440 or ((p < 0.66) and 554.37 or 659.25)
        local env = (1 - p * 0.7) * math.min(1, p * 16)
        return (math.sin(2 * math.pi * freq * t) * 0.26 + math.sin(4 * math.pi * freq * t) * 0.08) * env
    end)

    -- Makas (shrink): hızlı aşağı kayan kesme sesi
    sfxData.shrink = createToneSoundData(0.14, function(t, p)
        local freq = 780 - 440 * p
        local env = (1 - p)
        return math.sin(2 * math.pi * freq * t) * 0.30 * env
    end)

    -- Buton tıklama: kısa yumuşak tık
    sfxData.click = createToneSoundData(0.045, function(t, p)
        local freq = 620 - 120 * p
        local env = (1 - p) * (1 - p)
        return math.sin(2 * math.pi * freq * t) * 0.22 * env
    end)

    -- Çarpışma / Game Over: kalın düşen ton
    sfxData.gameover = createToneSoundData(0.35, function(t, p)
        local freq = 220 * (1 - 0.62 * p)
        local env = (1 - p)
        local sq = (math.sin(2 * math.pi * freq * t) >= 0) and 1 or -1
        return (math.sin(2 * math.pi * freq * t) * 0.25 + sq * 0.10) * env
    end)

    -- Zafer (win): neşeli yükselen fanfar
    sfxData.win = createToneSoundData(0.45, function(t, p)
        local freq = (p < 0.25) and 523.25
            or ((p < 0.50) and 659.25
            or ((p < 0.75) and 783.99 or 1046.5))
        local env = (1 - p * 0.35) * math.min(1, p * 20)
        return math.sin(2 * math.pi * freq * t) * 0.30 * env
    end)

    return sfxData
end

local function buildProceduralMusic()
    -- 4 saniyelik yumuşak, kulak yormayan döngüsel arcade synth altyapısı
    local notes = { 130.81, 164.81, 196.00, 164.81, 146.83, 174.61, 220.00, 196.00 }
    local noteDur = 0.5
    local totalDur = #notes * noteDur
    return createToneSoundData(totalDur, function(t)
        local idx = math.floor(t / noteDur) % #notes + 1
        local localT = t % noteDur
        local localP = localT / noteDur
        local freq = notes[idx]
        local env = math.sin(math.pi * localP) * 0.65 + 0.35
        local bass = math.sin(2 * math.pi * freq * t) * 0.14
        local pad = math.sin(2 * math.pi * (freq * 2) * t) * 0.05
        return (bass + pad) * env
    end)
end

function AudioManager.new(opts)
    opts = opts or {}
    local poolSize = tonumber(opts.sfxPoolSize) or AudioManager.SFX_POOL_SIZE
    if poolSize < 1 then poolSize = 1 end
    return setmetatable({
        sfxEnabled = true,
        musicEnabled = true,
        vibrationEnabled = true,
        sfxVolume = 0.8,
        musicVolume = 0.35,
        sfxPoolSize = math.floor(poolSize),
        sfx = {},
        sfxPools = {},
        sfxPoolCursor = {},
        music = {},
        currentMusicName = nil,
    }, AudioManager)
end

function AudioManager:_registerSfxSource(name, source)
    self.sfx[name] = source
    local pool = { source }
    for i = 2, self.sfxPoolSize do
        local ok, cloned = pcall(source.clone, source)
        if ok and cloned then
            pool[#pool + 1] = cloned
        else
            break
        end
    end
    self.sfxPools[name] = pool
    self.sfxPoolCursor[name] = 1
end

function AudioManager:getSfxPoolSize(name)
    local pool = self.sfxPools[name]
    return pool and #pool or 0
end

function AudioManager:syncFromSettings(settings)
    if type(settings) ~= "table" then
        return
    end
    if type(settings.sfx) == "boolean" then
        self.sfxEnabled = settings.sfx
    end
    if type(settings.music) == "boolean" then
        self:setMusicEnabled(settings.music)
    end
    if type(settings.vibration) == "boolean" then
        self.vibrationEnabled = settings.vibration
    end
end

function AudioManager:setSfxEnabled(enabled)
    self.sfxEnabled = enabled and true or false
end

function AudioManager:setVibrationEnabled(enabled)
    self.vibrationEnabled = enabled and true or false
end

function AudioManager:setMusicEnabled(enabled)
    self.musicEnabled = enabled and true or false
    local current = self.currentMusicName and self.music[self.currentMusicName]
    if not current then
        return
    end
    if self.musicEnabled then
        current:setVolume(self.musicVolume)
        if not current:isPlaying() then
            current:play()
        end
    else
        current:pause()
    end
end

function AudioManager:loadSfx(name, path)
    if not (love and love.audio and love.filesystem and love.filesystem.getInfo(path)) then
        return false
    end
    local ok, source = pcall(love.audio.newSource, path, "static")
    if ok and source then
        self:_registerSfxSource(name, source)
        return true
    end
    return false
end

function AudioManager:loadMusic(name, path)
    if not (love and love.audio and love.filesystem and love.filesystem.getInfo(path)) then
        return false
    end
    local ok, source = pcall(love.audio.newSource, path, "stream")
    if ok and source then
        source:setLooping(true)
        self.music[name] = source
        return true
    end
    return false
end

function AudioManager:loadDefaultAudio()
    if not (love and love.audio) then
        return false
    end

    local sfxNames = { "eat", "golden", "powerup", "shrink", "click", "gameover", "win" }
    local missingSfx = false
    for _, name in ipairs(sfxNames) do
        local loaded = self:loadSfx(name, "assets/audio/sfx/" .. name .. ".wav")
            or self:loadSfx(name, "assets/audio/sfx/" .. name .. ".ogg")
        if not loaded then
            missingSfx = true
        end
    end

    if missingSfx and love.sound and love.sound.newSoundData then
        local ok, generated = pcall(buildProceduralSfx)
        if ok and generated then
            for name, soundData in pairs(generated) do
                if not self.sfx[name] then
                    local okSrc, src = pcall(love.audio.newSource, soundData, "static")
                    if okSrc and src then
                        self:_registerSfxSource(name, src)
                    end
                end
            end
        end
    end

    local loadedMusic = self:loadMusic("bgm", "assets/audio/music/bgm.ogg")
        or self:loadMusic("bgm", "assets/audio/music/bgm.wav")
    if not loadedMusic and love.sound and love.sound.newSoundData then
        local ok, musicData = pcall(buildProceduralMusic)
        if ok and musicData then
            local okSrc, src = pcall(love.audio.newSource, musicData, "static")
            if okSrc and src then
                src:setLooping(true)
                self.music.bgm = src
            end
        end
    end

    return true
end

function AudioManager:playSfx(name, pitch)
    if not self.sfxEnabled then
        return false
    end
    local pool = self.sfxPools[name]
    if not pool or #pool == 0 then
        local fallback = self.sfx[name]
        if not fallback then
            return false
        end
        self:_registerSfxSource(name, fallback)
        pool = self.sfxPools[name]
    end

    -- Önce boşta (çalmayan) bir havuz kaynağı bul; hepsi doluysa round-robin ile yeniden kullan
    local chosen = nil
    local count = #pool
    local startIdx = self.sfxPoolCursor[name] or 1
    for offset = 0, count - 1 do
        local idx = ((startIdx - 1 + offset) % count) + 1
        local candidate = pool[idx]
        if candidate and not candidate:isPlaying() then
            chosen = candidate
            self.sfxPoolCursor[name] = (idx % count) + 1
            break
        end
    end

    if not chosen then
        chosen = pool[startIdx]
        self.sfxPoolCursor[name] = (startIdx % count) + 1
        if chosen then
            chosen:stop()
        end
    end

    if not chosen then
        return false
    end

    chosen:setVolume(self.sfxVolume)
    if type(pitch) == "number" and pitch == pitch then
        chosen:setPitch(clamp(pitch, 0.1, 4.0))
    else
        chosen:setPitch(1.0)
    end
    chosen:play()
    return true
end

function AudioManager:playMusic(name)
    local nextSource = self.music[name]
    if not nextSource then
        return false
    end
    if self.currentMusicName and self.currentMusicName ~= name then
        self:stopMusic()
    end
    self.currentMusicName = name
    nextSource:setVolume(self.musicVolume)
    if self.musicEnabled then
        nextSource:play()
    end
    return true
end

function AudioManager:stopMusic()
    local current = self.currentMusicName and self.music[self.currentMusicName]
    if current then
        current:stop()
    end
    self.currentMusicName = nil
end

function AudioManager:vibrate(seconds)
    if not self.vibrationEnabled then
        return false
    end
    if love and love.system and love.system.vibrate then
        local ok = pcall(love.system.vibrate, seconds or 0.03)
        return ok
    end
    return false
end

return AudioManager
