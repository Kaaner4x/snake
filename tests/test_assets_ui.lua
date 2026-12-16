-- Faz 5 Testleri: Varlık Bütünlüğü, FontManager, AudioManager Havuzu ve Mobil UI/UX Ergonomisi

local Config = require("src.config")
local FontManager = require("src.core.font_manager")
local AudioManager = require("src.core.audio_manager")
local StateManager = require("src.core.state_manager")
local Input = require("src.core.input")
local SaveManager = require("src.core.save_manager")
local MenuState = require("src.states.menu_state")
local PlayState = require("src.states.play_state")
local PauseState = require("src.states.pause_state")
local GameOverState = require("src.states.gameover_state")
local SettingsState = require("src.states.settings_state")

local function readHeader(path, bytes)
    local fh = io.open(path, "rb")
    if not fh then
        return nil
    end
    local data = fh:read(bytes)
    fh:close()
    return data
end

local function createMockSource()
    local cloneCount = 0
    local function newInstance(isRoot)
        local inst = {
            playing = false,
            volume = 1.0,
            pitch = 1.0,
            stopCount = 0,
            playCount = 0,
            isRoot = isRoot,
        }
        function inst:isPlaying() return self.playing end
        function inst:play() self.playing = true; self.playCount = self.playCount + 1 end
        function inst:stop() self.playing = false; self.stopCount = self.stopCount + 1 end
        function inst:pause() self.playing = false end
        function inst:setVolume(v) self.volume = v end
        function inst:setPitch(p) self.pitch = p end
        function inst:clone()
            cloneCount = cloneCount + 1
            return newInstance(false)
        end
        return inst
    end
    local root = newInstance(true)
    return root, function() return cloneCount end
end

local function rectsOverlap(a, b)
    return a.x < b.x + b.width
        and a.x + a.width > b.x
        and a.y < b.y + b.height
        and a.y + a.height > b.y
end

return function(t)
    t.test("Assets: Turkish TTF font, 7 WAV SFX, OGG BGM, and LICENSES.md exist with valid headers", function()
        local base = love.filesystem.getSourceBaseDirectory()

        -- TrueType font header (00 01 00 00)
        local fontHdr = readHeader(base .. "/assets/fonts/cascadia_mono.ttf", 4)
        assert(fontHdr ~= nil, "Missing assets/fonts/cascadia_mono.ttf")
        t.assertEq(fontHdr, "\0\1\0\0", "Invalid TrueType font header")

        -- 7 SFX WAV headers (RIFF....WAVE)
        local sfxNames = { "eat", "golden", "powerup", "shrink", "click", "gameover", "win" }
        for _, name in ipairs(sfxNames) do
            local path = base .. "/assets/audio/sfx/" .. name .. ".wav"
            local hdr = readHeader(path, 12)
            assert(hdr ~= nil, "Missing SFX file: " .. name .. ".wav")
            t.assertEq(hdr:sub(1, 4), "RIFF", name .. ".wav missing RIFF header")
            t.assertEq(hdr:sub(9, 12), "WAVE", name .. ".wav missing WAVE header")
        end

        -- BGM Ogg Vorbis header (OggS)
        local oggHdr = readHeader(base .. "/assets/audio/music/bgm.ogg", 4)
        assert(oggHdr ~= nil, "Missing assets/audio/music/bgm.ogg")
        t.assertEq(oggHdr, "OggS", "Invalid Ogg container header for bgm.ogg")

        -- License documentation
        local fh = assert(io.open(base .. "/assets/LICENSES.md", "r"), "Missing assets/LICENSES.md")
        local licText = fh:read("*a")
        fh:close()
        assert(licText:find("SIL Open Font License", 1, true) ~= nil, "LICENSES.md must record OFL font license")
        assert(licText:find("CC0", 1, true) ~= nil, "LICENSES.md must record CC0 audio license")
    end)

    t.test("FontManager: degrades safely in headless mode without love.graphics", function()
        local fm = FontManager.new()
        t.assertEq(fm:load(), false)
        t.assertEq(fm.isLoaded, false)
        t.assertEq(fm:get("title"), nil)
        t.assertEq(fm:set("title"), nil)
    end)

    t.test("AudioManager: SFX voice pool bounds clones and reuses voices round-robin", function()
        local am = AudioManager.new({ sfxPoolSize = 4 })
        local root, getClones = createMockSource()
        am:_registerSfxSource("eat", root)

        t.assertEq(am:getSfxPoolSize("eat"), 4)
        t.assertEq(getClones(), 3) -- 1 root + 3 clones = 4 voices

        -- 10 hızlı ardışık çalma: asla yeni clone() üretmemeli, havuzu döndürmeli
        for i = 1, 10 do
            t.assertEq(am:playSfx("eat", 1.0 + i * 0.1), true)
        end
        t.assertEq(getClones(), 3)

        -- Tüm havuz kaynakları çalarken sonraki çalma eski kaynağı durdurup yeniden kullanmalı
        local totalStops = 0
        for _, src in ipairs(am.sfxPools.eat) do
            totalStops = totalStops + src.stopCount
        end
        t.assertEq(totalStops, 6) -- ilk 4 boştu, kalan 6 round-robin ile durdurulup yeniden çalındı

        -- NaN pitch koruması ve sfxEnabled = false kontrolü
        am:playSfx("eat", 0 / 0)
        am:setSfxEnabled(false)
        t.assertEq(am:playSfx("eat", 1.2), false)
    end)

    t.test("Mobile UI/UX: all buttons meet >=44px touch target, stay inside Safe Area, and do not overlap", function()
        local files = {}
        local memStorage = {
            read = function(p) return files[p], files[p] and nil or "not_found" end,
            write = function(p, c) files[p] = c; return true end,
        }
        local app = {}
        app.saveManager = SaveManager.new({ storage = memStorage })
        app.saveManager:load()
        app.audioManager = AudioManager.new()
        app.input = Input.new({ controlMode = "dpad" })
        app.stateManager = StateManager.new()

        local menu = MenuState.new(app)
        local play = PlayState.new(app)
        local pause = PauseState.new(app)
        local gameover = GameOverState.new(app)
        local settings = SettingsState.new(app)

        local groups = {
            { name = "MenuState", buttons = menu.buttons },
            { name = "PauseState", buttons = pause.buttons },
            { name = "GameOverState", buttons = gameover.buttons },
            { name = "SettingsState", buttons = settings.buttons },
            { name = "Hud.pauseBtn", buttons = { play.hud.pauseBtn } },
            { name = "Hud.dpadButtons", buttons = play.hud.dpadButtons },
        }

        local vw = Config.SCREEN.VIRTUAL_WIDTH
        local vh = Config.SCREEN.VIRTUAL_HEIGHT

        for _, grp in ipairs(groups) do
            for i, btn in ipairs(grp.buttons) do
                local tag = string.format("%s[%d] (%s)", grp.name, i, tostring(btn.label))
                assert(btn.width >= 44, tag .. " width < 44: " .. tostring(btn.width))
                assert(btn.height >= 44, tag .. " height < 44: " .. tostring(btn.height))
                assert(btn.x >= 0 and btn.y >= 0, tag .. " out of top-left Safe Area")
                assert(btn.x + btn.width <= vw and btn.y + btn.height <= vh, tag .. " out of bottom-right Safe Area")
            end
            for i = 1, #grp.buttons do
                for j = i + 1, #grp.buttons do
                    assert(
                        not rectsOverlap(grp.buttons[i], grp.buttons[j]),
                        string.format("%s buttons %d and %d overlap", grp.name, i, j)
                    )
                end
            end
        end

        -- HUD Pause butonu üst HUD bandında, power-up rozet bandının (y=64) üstünde kalmalı
        local pBtn = play.hud.pauseBtn
        assert(pBtn.y + pBtn.height <= 64, "HUD pause button overlaps power-up pill band")

        -- Tüm D-Pad butonları alt kontrol bandı (CONTROLS) içinde kalmalı
        local ctrl = Config.LAYOUT.CONTROLS
        for _, btn in ipairs(play.hud.dpadButtons) do
            assert(btn.y >= ctrl.y and btn.y + btn.height <= ctrl.y + ctrl.height, "D-Pad button outside CONTROLS band")
        end
    end)
end
