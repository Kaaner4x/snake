-- Faz 3: Ses ve Müzik Yöneticisi İskeleti (AudioManager)
-- Faz 5'te gerçek .wav/.ogg varlıkları assets/audio/ altına eklendiğinde doğrudan kullanılır.

local AudioManager = {}
AudioManager.__index = AudioManager

function AudioManager.new()
    return setmetatable({
        sfxEnabled = true,
        musicEnabled = true,
        sfxVolume = 0.8,
        musicVolume = 0.5,
        sfx = {},
        music = {},
        currentMusicName = nil,
    }, AudioManager)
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
end

function AudioManager:setSfxEnabled(enabled)
    self.sfxEnabled = enabled and true or false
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
        self.sfx[name] = source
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

function AudioManager:playSfx(name, pitch)
    if not self.sfxEnabled then
        return false
    end
    local source = self.sfx[name]
    if not source then
        return false
    end
    local instance = source:clone()
    instance:setVolume(self.sfxVolume)
    if pitch then
        instance:setPitch(pitch)
    end
    instance:play()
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

return AudioManager
