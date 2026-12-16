-- Faz 3 Mimari Testleri: Altın Kural, StateManager, Viewport, Input, SaveManager

local StateManager = require("src.core.state_manager")
local Viewport = require("src.core.viewport")
local Input = require("src.core.input")
local SaveManager = require("src.core.save_manager")
local Button = require("src.ui.button")

return function(t)
    t.test("Architecture: src/game/ contains zero love.* references", function()
        local base = love.filesystem.getSourceBaseDirectory()
        local gameFiles = {
            "src/game/board.lua",
            "src/game/snake.lua",
            "src/game/food_spawner.lua",
            "src/game/powerups.lua",
            "src/game/levels.lua",
            "src/game/simulation.lua",
        }
        for _, relPath in ipairs(gameFiles) do
            local fh = assert(io.open(base .. "/" .. relPath, "r"), "Cannot open " .. relPath)
            local content = fh:read("*a")
            fh:close()
            local found = content:match("[^%w_]love%.[%w_]+") or content:match("^love%.[%w_]+")
            t.assertEq(found, nil, relPath .. " must not reference love.*")
        end
    end)

    t.test("Architecture: src/game/ runs cleanly with _G.love = nil", function()
        local savedLove = _G.love
        _G.love = nil
        local ok, err = pcall(function()
            local Simulation = require("src.game.simulation")
            local sim = Simulation.new({
                rng = function() return 1 end,
            })
            sim:enqueueDirection("up")
            sim:update(0.2)
            assert(sim.tickCount >= 1)
        end)
        _G.love = savedLove
        assert(ok, "src/game failed without _G.love: " .. tostring(err))
    end)

    t.test("StateManager: switch, push, pop, lifecycle and opaque draw order", function()
        local sm = StateManager.new()
        local log = {}

        local menu = {
            isOpaque = true,
            enter = function() log[#log + 1] = "menu:enter" end,
            exit = function() log[#log + 1] = "menu:exit" end,
            draw = function() log[#log + 1] = "menu:draw" end,
        }
        local play = {
            isOpaque = true,
            enter = function() log[#log + 1] = "play:enter" end,
            pause = function() log[#log + 1] = "play:pause" end,
            resume = function() log[#log + 1] = "play:resume" end,
            exit = function() log[#log + 1] = "play:exit" end,
            draw = function() log[#log + 1] = "play:draw" end,
        }
        local pause = {
            isOpaque = false,
            enter = function() log[#log + 1] = "pause:enter" end,
            exit = function() log[#log + 1] = "pause:exit" end,
            draw = function() log[#log + 1] = "pause:draw" end,
        }

        sm:switch(menu)
        sm:switch(play)
        sm:push(pause)
        t.assertEq(sm:size(), 2)
        t.assertEq(sm:current(), pause)

        sm:draw() -- play:draw then pause:draw
        sm:pop()
        t.assertEq(sm:current(), play)

        sm:push(pause)
        sm:switch(menu) -- exits pause AND play
        t.assertEq(sm:size(), 1)
        t.assertEq(sm:current(), menu)

        local joined = table.concat(log, ",")
        t.assertEq(
            joined,
            "menu:enter,menu:exit,play:enter,play:pause,pause:enter,play:draw,pause:draw,pause:exit,play:resume,play:pause,pause:enter,pause:exit,play:exit,menu:enter"
        )
    end)

    t.test("Viewport: Safe Area scaling, centering, round-trip coords, and 0x0 guard", function()
        local vp = Viewport.new(540, 960)
        -- 19.5:9 telefon (390x844), üst çentik 44px, alt sistem çubuğu 34px -> safeH = 766
        vp:update(390, 844, 0, 44, 390, 766)

        local expectedScale = math.min(390 / 540, 766 / 960)
        t.assertNear(vp.scale, expectedScale, 1e-6)
        t.assertNear(vp.offsetX, (390 - 540 * expectedScale) / 2, 1e-6)
        t.assertNear(vp.offsetY, 44 + (766 - 960 * expectedScale) / 2, 1e-6)

        local sx, sy = vp:toScreen(270, 480)
        local vx, vy = vp:toVirtual(sx, sy)
        t.assertNear(vx, 270, 1e-5)
        t.assertNear(vy, 480, 1e-5)

        -- Minimize / 0x0 pencere koruması (scale 0 veya NaN olmamalı)
        vp:update(0, 0, 0, 0, 0, 0)
        t.assertNear(vp.scale, expectedScale, 1e-6)
    end)

    t.test("Input: keyboard mapping, swipe threshold, continuous swipe, and dpad mode", function()
        local dirs = {}
        local actions = {}
        local input = Input.new({
            swipeThreshold = 30,
            onDirection = function(d) dirs[#dirs + 1] = d end,
            onAction = function(a) actions[#actions + 1] = a end,
        })

        input:keypressed("w")
        input:keypressed("right")
        input:keypressed("p")
        input:keypressed("acback")
        t.assertEq(table.concat(dirs, ","), "up,right")
        t.assertEq(table.concat(actions, ","), "pause,back")

        -- Eşik altı hareket (< 30px) tetiklememeli
        input:touchpressed("t1", 100, 100)
        input:touchmoved("t1", 120, 110)
        t.assertEq(#dirs, 2)

        -- İkinci parmak (multi-touch) aktif swipe'ı bozmamalı
        input:touchpressed("t2", 200, 200)
        input:touchmoved("t2", 200, 300)
        t.assertEq(#dirs, 2)

        -- Eşik aşımı -> sağa, ardından parmağı kaldırmadan aşağı
        input:touchmoved("t1", 140, 105)
        input:touchmoved("t1", 142, 145)
        input:touchreleased("t1", 142, 145)
        t.assertEq(table.concat(dirs, ","), "up,right,right,down")

        -- D-Pad modunda swipe yoksayılır ama triggerDirection çalışır
        input:setControlMode("dpad")
        input:touchpressed("t3", 100, 100)
        input:touchmoved("t3", 200, 100)
        input:touchreleased("t3", 200, 100)
        t.assertEq(#dirs, 4)

        input:triggerDirection("left")
        t.assertEq(dirs[5], "left")
    end)

    t.test("SaveManager: round-trip persistence and corruption resilience", function()
        local files = {}
        local memStorage = {
            read = function(path)
                if not files[path] then return nil, "not_found" end
                return files[path]
            end,
            write = function(path, content)
                files[path] = content
                return true
            end,
        }

        local sm = SaveManager.new({ storage = memStorage })
        local data, loaded = sm:load()
        t.assertEq(loaded, false)
        t.assertEq(data.highScores.arcade, 0)

        t.assertEq(sm:setHighScore("arcade", 250), true)
        t.assertEq(sm:setHighScore("arcade", 100), false) -- daha düşük skor üzerine yazmaz
        sm:getSettings().controlMode = "dpad"
        sm:getSettings().sfx = false
        local okSave = sm:save()
        t.assertEq(okSave, true)

        -- Yeni örnek aynı veriyi eksiksiz geri yüklemeli
        local sm2 = SaveManager.new({ storage = memStorage })
        local data2, loaded2 = sm2:load()
        t.assertEq(loaded2, true)
        t.assertEq(data2.highScores.arcade, 250)
        t.assertEq(data2.settings.controlMode, "dpad")
        t.assertEq(data2.settings.sfx, false)

        -- Bozuk JSON dosyası oyunu çökertmemeli, varsayılanlara dönmeli
        files[SaveManager.DEFAULT_FILENAME] = "{broken json!!!"
        local sm3 = SaveManager.new({ storage = memStorage })
        local data3, loaded3 = sm3:load()
        t.assertEq(loaded3, false)
        assert(sm3.lastError ~= nil)
        t.assertEq(data3.highScores.arcade, 0)
        t.assertEq(data3.settings.controlMode, "swipe")

        -- Geçersiz tip/değer içeren JSON sanitize edilmeli
        files[SaveManager.DEFAULT_FILENAME] =
            '{"highScores":{"arcade":-50,"classic":"bad"},"settings":{"controlMode":"invalid","sfx":"yes"}}'
        local sm4 = SaveManager.new({ storage = memStorage })
        local data4, loaded4 = sm4:load()
        t.assertEq(loaded4, true)
        t.assertEq(data4.highScores.arcade, 0)
        t.assertEq(data4.highScores.classic, 0)
        t.assertEq(data4.settings.controlMode, "swipe")
        t.assertEq(data4.settings.sfx, true)

        -- Depolama hatası (error throw) pcall ile yakalanmalı
        local brokenStorage = {
            read = function() error("disk I/O error") end,
            write = function() error("disk full") end,
        }
        local sm5 = SaveManager.new({ storage = brokenStorage })
        local data5, loaded5 = sm5:load()
        t.assertEq(loaded5, false)
        t.assertEq(data5.saveVersion, SaveManager.SAVE_VERSION)
        local saveOk5 = sm5:save()
        t.assertEq(saveOk5, false)

        -- Derin iç içe bozuk JSON (stack overflow koruması)
        files[SaveManager.DEFAULT_FILENAME] = string.rep("[", 100) .. string.rep("]", 100)
        local sm6 = SaveManager.new({ storage = memStorage })
        local data6, loaded6 = sm6:load()
        t.assertEq(loaded6, false)
        t.assertEq(data6.saveVersion, SaveManager.SAVE_VERSION)

        -- \uXXXX Unicode ve kontrol karakteri round-trip (encoder -> decoder tutarlılığı)
        files[SaveManager.DEFAULT_FILENAME] =
            '{"settings":{"selectedSkin":"y\\u0131lan_\\u015f\\u00fc"},"unlockedSkins":["classic","a\\u0001b"]}'
        local sm7 = SaveManager.new({ storage = memStorage })
        local data7, loaded7 = sm7:load()
        t.assertEq(loaded7, true)
        t.assertEq(data7.settings.selectedSkin, "yılan_şü")
        t.assertEq(data7.unlockedSkins[2], "a\1b")
        -- Kaydedip geri okuyarak kontrol karakteri \u0001 round-trip doğrulaması
        t.assertEq(sm7:save(), true)
        local sm7Reload = SaveManager.new({ storage = memStorage })
        local data7Reload, loaded7Reload = sm7Reload:load()
        t.assertEq(loaded7Reload, true)
        t.assertEq(data7Reload.unlockedSkins[2], "a\1b")

        -- RFC 8259 geçersiz sayılar (leading zero, trailing dot) reddedilmeli
        for _, badJson in ipairs({ '{"highScores":{"arcade":01}}', '{"highScores":{"arcade":123.}}' }) do
            files[SaveManager.DEFAULT_FILENAME] = badJson
            local smBad = SaveManager.new({ storage = memStorage })
            local _, okBad = smBad:load()
            t.assertEq(okBad, false)
        end
    end)

    t.test("SaveManager: default love.filesystem storage integration", function()
        local testFile = "test_roundtrip_save.json"
        if love.filesystem.getInfo(testFile) then
            love.filesystem.remove(testFile)
        end

        local sm = SaveManager.new({ filename = testFile })
        local _, loadedInitial = sm:load()
        t.assertEq(loadedInitial, false)

        sm:setHighScore("classic", 420)
        sm:getSettings().vibration = false
        sm:getSettings().controlMode = "dpad"
        local savedOk, saveErr = sm:save()

        if savedOk then
            local sm2 = SaveManager.new({ filename = testFile })
            local data2, loaded2 = sm2:load()
            t.assertEq(loaded2, true)
            t.assertEq(data2.highScores.classic, 420)
            t.assertEq(data2.settings.vibration, false)
            t.assertEq(data2.settings.controlMode, "dpad")
            love.filesystem.remove(testFile)
        else
            -- Sandboxed / read-only save dir: must fail gracefully without crashing
            assert(type(saveErr) == "string" and #saveErr > 0, "Expected non-empty saveErr")
            t.assertEq(sm.lastError, saveErr)
            local fallbackData, fallbackLoaded = sm:load()
            t.assertEq(fallbackLoaded, false)
            t.assertEq(fallbackData.saveVersion, SaveManager.SAVE_VERSION)
        end
    end)

    t.test("States integration: Settings toggles, Pause auto-trigger, and mode preservation", function()
        local AudioManager = require("src.core.audio_manager")
        local MenuState = require("src.states.menu_state")
        local PlayState = require("src.states.play_state")
        local PauseState = require("src.states.pause_state")
        local GameOverState = require("src.states.gameover_state")
        local SettingsState = require("src.states.settings_state")

        local files = {}
        local memStorage = {
            read = function(p) return files[p], files[p] and nil or "not_found" end,
            write = function(p, c) files[p] = c; return true end,
        }

        local app = {}
        app.saveManager = SaveManager.new({ storage = memStorage })
        app.saveManager:load()
        app.audioManager = AudioManager.new()
        app.input = Input.new({ controlMode = "swipe" })
        app.stateManager = StateManager.new()
        app.states = {
            menu = MenuState.new(app),
            play = PlayState.new(app),
            pause = PauseState.new(app),
            gameover = GameOverState.new(app),
            settings = SettingsState.new(app),
        }

        app.stateManager:switch(app.states.menu)
        t.assertEq(app.stateManager:current(), app.states.menu)

        -- SettingsState aç ve vibration + controlMode değiştir
        app.stateManager:push(app.states.settings)
        t.assertEq(app.stateManager:current(), app.states.settings)
        app.states.settings.vibrationBtn.onClick()
        app.states.settings.controlBtn.onClick()
        t.assertEq(app.saveManager:getSettings().vibration, false)
        t.assertEq(app.saveManager:getSettings().controlMode, "dpad")
        app.stateManager:pop()
        t.assertEq(app.stateManager:current(), app.states.menu)

        -- Classic modunda başlat (ayarlarda arcade seçili olsa bile)
        app.stateManager:switch(app.states.play, { mode = "classic" })
        t.assertEq(app.states.play.sim.mode, "classic")

        -- love.focus(false) otomatik PauseState'e geçmeli
        app.stateManager:focus(false)
        t.assertEq(app.stateManager:current(), app.states.pause)

        -- PauseState -> RESTART classic modunu korumalı
        app.states.pause.buttons[2].onClick()
        t.assertEq(app.stateManager:current(), app.states.play)
        t.assertEq(app.states.play.sim.mode, "classic")

        -- GameOverState -> PLAY AGAIN classic modunu korumalı
        app.states.play.sim.isGameOver = true
        app.states.play.sim.score = 120
        app.stateManager:update(0.016)
        t.assertEq(app.stateManager:current(), app.states.gameover)
        t.assertEq(app.saveManager:getHighScore("classic"), 120)

        app.states.gameover.buttons[1].onClick()
        t.assertEq(app.stateManager:current(), app.states.play)
        t.assertEq(app.states.play.sim.mode, "classic")
    end)

    t.test("Architecture: loading all src/ modules leaks zero globals", function()
        local before = {}
        for k in pairs(_G) do
            before[k] = true
        end

        local modules = {
            "src.config",
            "src.core.state_manager",
            "src.core.viewport",
            "src.core.input",
            "src.core.save_manager",
            "src.core.audio_manager",
            "src.core.font_manager",
            "src.game.board",
            "src.game.snake",
            "src.game.food_spawner",
            "src.game.powerups",
            "src.game.levels",
            "src.game.simulation",
            "src.render.board_renderer",
            "src.render.snake_renderer",
            "src.render.effects",
            "src.render.hud",
            "src.ui.button",
            "src.states.menu_state",
            "src.states.play_state",
            "src.states.pause_state",
            "src.states.gameover_state",
            "src.states.settings_state",
        }
        for _, m in ipairs(modules) do
            require(m)
        end

        local leaked = {}
        for k in pairs(_G) do
            if not before[k] then
                leaked[#leaked + 1] = tostring(k)
            end
        end
        t.assertEq(#leaked, 0, "Leaked globals: " .. table.concat(leaked, ", "))
    end)

    t.test("UI Button: mouse and touch hit-testing, release-outside cancel, pointer isolation", function()
        local clicks = 0
        local btn = Button.new({
            x = 100,
            y = 200,
            width = 120,
            height = 50,
            label = "TEST",
            onClick = function() clicks = clicks + 1 end,
        })

        -- İçerde bas, içerde bırak -> tıklandı
        t.assertEq(btn:pointerPressed(150, 225, "t1"), true)
        -- Farklı parmak bırakması etkilememeli
        t.assertEq(btn:pointerReleased(150, 225, "t2"), false)
        t.assertEq(clicks, 0)
        -- Aynı parmak bırakması tetiklemeli
        t.assertEq(btn:pointerReleased(150, 225, "t1"), true)
        t.assertEq(clicks, 1)

        -- İçerde bas, dışarda bırak -> iptal
        t.assertEq(btn:pointerPressed(150, 225, "mouse"), true)
        t.assertEq(btn:pointerReleased(10, 10, "mouse"), false)
        t.assertEq(clicks, 1)
    end)
end
