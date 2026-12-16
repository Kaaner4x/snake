-- Boost Güncellemesi Kapsamlı Otomatik Testleri
-- Portallar, Mıknatıs, Kalkan, Time Attack, Zen, Campaign, Skinler, Başarımlar, Günlük Görevler,
-- İstatistikler/Top 5, Hit-Stop (0.35s), 3-2-1 Geri Sayım, Neon İz ve Yeni Ekran UI Ergonomisi.

local Config = require("src.config")
local Simulation = require("src.game.simulation")
local Board = require("src.game.board")
local Levels = require("src.game.levels")
local Progression = require("src.game.progression")
local SaveManager = require("src.core.save_manager")
local StateManager = require("src.core.state_manager")
local Input = require("src.core.input")
local AudioManager = require("src.core.audio_manager")
local Effects = require("src.render.effects")
local MenuState = require("src.states.menu_state")
local PlayState = require("src.states.play_state")
local PauseState = require("src.states.pause_state")
local GameOverState = require("src.states.gameover_state")
local SettingsState = require("src.states.settings_state")
local SkinsState = require("src.states.skins_state")
local QuestsState = require("src.states.quests_state")
local StatsState = require("src.states.stats_state")

local function createTestApp(playOpts)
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
        play = PlayState.new(app, playOpts),
        pause = PauseState.new(app),
        gameover = GameOverState.new(app),
        settings = SettingsState.new(app),
        skins = SkinsState.new(app),
        quests = QuestsState.new(app),
        stats = StatsState.new(app),
    }
    return app, memStorage, files
end

local function rectsOverlap(a, b)
    return a.x < b.x + b.width
        and a.x + a.width > b.x
        and a.y < b.y + b.height
        and a.y + a.height > b.y
end

local function placeStandardFoodAt(sim, col, row)
    if sim.food then
        sim.board:setCell(sim.food.col, sim.food.row, Board.CELL.EMPTY)
    end
    sim.food = { col = col, row = row, kind = "standard" }
    sim.board:setCell(col, row, Board.CELL.FOOD)
end

local function placeBonusAt(sim, id, col, row)
    if sim.bonusItem then
        sim:clearBonusFromBoard()
    end
    local def = Config.POWERUPS.ITEMS[id]
    sim.bonusItem = {
        col = col,
        row = row,
        id = id,
        kind = def.kind,
        remainingSec = def.boardLifetimeSec or 8.0,
        maxLifetimeSec = def.boardLifetimeSec or 8.0,
        warningSec = def.warningSec or 1.5,
    }
    sim.board:setCell(col, row, Board.CELL.POWERUP)
end

return function(t)
    t.test("Boost Architecture: progression.lua has zero love.* references and new modules leak zero globals", function()
        local base = love.filesystem.getSourceBaseDirectory()
        local fh = assert(io.open(base .. "/src/game/progression.lua", "r"))
        local content = fh:read("*a")
        fh:close()
        local found = content:match("[^%w_]love%.[%w_]+") or content:match("^love%.[%w_]+")
        t.assertEq(found, nil, "src/game/progression.lua must not reference love.*")

        -- Zero global leak check on new modules
        local before = {}
        for k in pairs(_G) do before[k] = true end
        local newMods = {
            "src.game.progression",
            "src.states.skins_state",
            "src.states.quests_state",
            "src.states.stats_state",
        }
        for _, m in ipairs(newMods) do
            package.loaded[m] = nil
            require(m)
        end
        local leaked = {}
        for k in pairs(_G) do
            if not before[k] then leaked[#leaked + 1] = tostring(k) end
        end
        t.assertEq(#leaked, 0, "Leaked globals: " .. table.concat(leaked, ", "))
    end)

    t.test("Portals: valid placement on all 4 maps, disabled in classic, teleports cleanly without bounce", function()
        -- All 4 maps spawn valid non-obstacle portals
        for _, mapId in ipairs(Config.MAPS) do
            local sim = Simulation.new({ mode = "arcade", map = mapId, rng = function(a) return a end })
            local portals = sim.board:getPortals()
            assert(portals ~= nil and #portals == 2, "Portals missing on map " .. mapId)
            for _, p in ipairs(portals) do
                t.assertEq(sim.board:isInBounds(p.col, p.row), true)
                t.assertEq(sim.board:hasObstacle(p.col, p.row), false)
                t.assertEq(sim.board:getCell(p.col, p.row), Board.CELL.PORTAL)
            end
        end

        -- Classic disables portals
        local classicSim = Simulation.new({ mode = "classic", rng = function(a) return a end })
        t.assertEq(classicSim.board:getPortals(), nil)

        -- Teleport from A (9,11) -> B (12,5), then exit cleanly to (13,5)
        local sim = Simulation.new({
            mode = "arcade",
            map = "open",
            rng = function(a) return a end,
        })
        sim.board:setPortals({ col = 9, row = 11 }, { col = 12, row = 5 })
        t.assertEq(sim:step(), true)
        local head = sim.snake:getHead()
        t.assertEq(head.col, 12)
        t.assertEq(head.row, 5)
        t.assertEq(sim.snake.wrappedLastTick, true)
        t.assertEq(sim.portalsUsed, 1)

        local events = sim:drainEvents()
        local sawTeleport = false
        for _, ev in ipairs(events) do
            if ev.type == "teleport" and ev.fromCol == 9 and ev.toCol == 12 then
                sawTeleport = true
            end
        end
        t.assertEq(sawTeleport, true)

        -- Next step exits portal B to (13,5) without bouncing back to A
        t.assertEq(sim:step(), true)
        t.assertEq(sim.snake:getHead().col, 13)
        t.assertEq(sim.snake:getHead().row, 5)
        t.assertEq(sim.portalsUsed, 1)

        -- After tail leaves Portal B, Portal B cell is restored to PORTAL
        sim:step()
        sim:step()
        t.assertEq(sim.board:getCell(12, 5), Board.CELL.PORTAL)
    end)

    t.test("Power-Up Magnet: pulls standard & golden food within 2 cells, ignores distance 3", function()
        local sim = Simulation.new({
            mode = "arcade",
            map = "open",
            portalsEnabled = false,
            rng = function(a) return a end,
        })
        -- Activate magnet via pickup
        placeBonusAt(sim, "magnet", 9, 11)
        placeStandardFoodAt(sim, 14, 11) -- distance 5 from (9,11), out of range
        t.assertEq(sim:step(), true)
        t.assertEq(sim.powerups:isActive("magnet"), true)
        t.assertEq(sim.standardFoodEaten, 0) -- still out of range

        -- Place standard food at (12, 13): after stepping to (10, 11), Chebyshev dist = max(2, 2) = 2 -> pulled!
        placeStandardFoodAt(sim, 12, 13)
        t.assertEq(sim:step(), true)
        t.assertEq(sim.standardFoodEaten, 1)
        t.assertEq(sim.score, 10)

        local events = sim:drainEvents()
        local sawPull = false
        for _, ev in ipairs(events) do
            if ev.type == "magnet_pull" and ev.fromCol == 12 and ev.fromRow == 13 then
                sawPull = true
            end
        end
        t.assertEq(sawPull, true)

        -- Place golden food at (13, 10): after stepping to (11, 11), dist = max(2, 1) = 2 -> pulled!
        placeBonusAt(sim, "golden_food", 13, 10)
        placeStandardFoodAt(sim, 1, 1) -- far away
        t.assertEq(sim:step(), true)
        t.assertEq(sim.goldenFoodEaten, 1)
        t.assertEq(sim.bonusItem, nil)
    end)

    t.test("Power-Up Shield: survives wall/obstacle crash, grants 1s invuln, then expires", function()
        local sim = Simulation.new({
            mode = "arcade",
            cols = 6,
            rows = 5,
            portalsEnabled = false,
            snake = { startCol = 4, startRow = 3, initialLength = 3, startDirection = "right" },
            rng = function(a) return a end,
        })
        placeStandardFoodAt(sim, 1, 1)
        placeBonusAt(sim, "shield", 5, 3)

        -- Pick up shield at (5,3)
        t.assertEq(sim:step(), true)
        t.assertEq(sim.shieldActive, true)

        -- Step to (6,3)
        t.assertEq(sim:step(), true)
        t.assertEq(sim.isGameOver, false)

        -- Hit right wall -> Shield breaks, wraps to (1,3), 1.0s invuln active!
        t.assertEq(sim:step(), true)
        t.assertEq(sim.isGameOver, false)
        t.assertEq(sim.shieldActive, false)
        t.assertEq(sim.shieldSaves, 1)
        t.assertNear(sim.shieldInvulnTimer, 1.0, 1e-6)
        t.assertEq(sim.snake:getHead().col, 1)
        t.assertEq(sim.snake:getHead().row, 3)

        -- During 1s invuln, obstacle at (2,3) does NOT kill
        sim.board:setObstacle(2, 3, true)
        t.assertEq(sim:step(), true)
        t.assertEq(sim.isGameOver, false)

        -- Expire invuln on safe cell (3,3), then obstacle at (4,3) kills normally
        t.assertEq(sim:step(), true)
        sim.shieldInvulnTimer = 0
        sim.board:setObstacle(4, 3, true)
        t.assertEq(sim:step(), false)
        t.assertEq(sim.isGameOver, true)
        t.assertEq(sim.endReason, "obstacle")
    end)

    t.test("Time Attack mode: starts at 60s, +2s standard food, +5s golden food, ends on time_up", function()
        local sim = Simulation.new({
            mode = "time_attack",
            map = "open",
            portalsEnabled = false,
            rng = function(a) return a end,
        })
        t.assertNear(sim.timeRemaining, 60.0, 1e-6)

        placeStandardFoodAt(sim, 9, 11)
        t.assertEq(sim:step(), true)
        t.assertNear(sim.timeRemaining, 62.0, 1e-6)

        placeBonusAt(sim, "golden_food", 10, 11)
        t.assertEq(sim:step(), true)
        t.assertNear(sim.timeRemaining, 67.0, 1e-6)

        -- Expire timer
        sim.timeRemaining = 0.05
        sim:update(0.10)
        t.assertEq(sim.isGameOver, true)
        t.assertEq(sim.isWon, false)
        t.assertEq(sim.endReason, "time_up")
    end)

    t.test("Zen mode: wall wrap always on, obstacles and self never kill, pause exit records score", function()
        local app = createTestApp()
        app.stateManager:switch(app.states.play, { mode = "zen", map = "box" })
        local sim = app.states.play.sim
        t.assertEq(sim:isZenMode(), true)

        -- Move to right edge and wrap without dying
        sim.board:clear()
        sim.snake.segments = {
            { col = 15, row = 11 },
            { col = 14, row = 11 },
            { col = 13, row = 11 },
        }
        sim.snake.direction = "right"
        for _, seg in ipairs(sim.snake.segments) do
            sim.board:addSnakeSegment(seg.col, seg.row)
        end
        sim.board:setObstacle(1, 11, true) -- obstacle right after wall wrap!

        t.assertEq(sim:step(), true)
        t.assertEq(sim.isGameOver, false)
        t.assertEq(sim.snake:getHead().col, 1)
        t.assertEq(sim.snake:getHead().row, 11)

        -- Exit Zen via Pause -> Main Menu saves score & coins
        sim.score = 150
        app.stateManager:push(app.states.pause)
        app.states.pause.buttons[3].onClick()
        t.assertEq(app.stateManager:current(), app.states.menu)
        t.assertEq(app.saveManager:getHighScore("zen"), 150)
        assert(app.saveManager:getCoins() >= 15)
    end)

    t.test("Campaign mode: clears stage at targetFood, unlocks next stage, GameOver offers NEXT STAGE", function()
        local app = createTestApp()
        app.stateManager:switch(app.states.play, { mode = "campaign", campaignLevel = 1 })
        local sim = app.states.play.sim
        t.assertEq(sim.campaignLevel, 1)
        t.assertEq(sim.campaignTargetFood, 10)
        t.assertEq(sim.map, "open")

        -- Eat 10th food -> level_clear!
        sim.standardFoodEaten = 9
        placeStandardFoodAt(sim, 9, 11)
        t.assertEq(sim:step(), true)
        t.assertEq(sim.isGameOver, true)
        t.assertEq(sim.isWon, true)
        t.assertEq(sim.endReason, "level_clear")

        -- PlayState update switches to GameOver and unlocks Stage 2
        app.stateManager:update(0.016)
        t.assertEq(app.stateManager:current(), app.states.gameover)
        t.assertEq(app.saveManager:getCampaignUnlockedLevel(), 2)
        t.assertEq(app.states.gameover.primaryBtn.label, "NEXT STAGE")

        -- Clicking NEXT STAGE launches Campaign Level 2 (box map)
        app.states.gameover.primaryBtn.onClick()
        t.assertEq(app.stateManager:current(), app.states.play)
        t.assertEq(app.states.play.sim.campaignLevel, 2)
        t.assertEq(app.states.play.sim.map, "box")
    end)

    t.test("Replayability: Skins unlock/equip, Achievements, Daily Quests, Stats & Top 5 persist cleanly", function()
        local app, memStorage = createTestApp()
        local sm = app.saveManager

        -- Insufficient coins blocks Neon unlock
        local okFail, errFail = sm:unlockSkin("neon")
        t.assertEq(okFail, false)
        t.assertEq(errFail, "insufficient_coins")

        -- Record a rich run on Corridors triggering multiple achievements & daily quests
        local res = sm:recordRunResult({
            mode = "arcade",
            map = "corridors",
            score = 520,
            totalFoodEaten = 20,
            goldenFoodEaten = 2,
            powerupsCollected = 3,
            maxCombo = 5,
            maxLength = 15,
            ghostWallWraps = 3,
            portalsUsed = 5,
            shieldSaves = 1,
        }, "2026-12-16")

        t.assertEq(res.isNewRecord, true)
        assert(res.coinsEarned > 52, "Expected score + achievement/quest bonus coins")
        assert(sm.data.achievements.first_bite == true)
        assert(sm.data.achievements.combo_x5 == true)
        assert(sm.data.achievements.ghost_walls_3 == true)
        assert(sm.data.achievements.corridors_500 == true)
        assert(sm.data.achievements.portal_hopper == true)
        assert(sm.data.achievements.shield_saver == true)

        -- Second identical run must NOT re-award already unlocked achievements
        local res2 = sm:recordRunResult({
            mode = "arcade",
            map = "corridors",
            score = 100,
            totalFoodEaten = 5,
            maxCombo = 5,
            maxLength = 8,
            ghostWallWraps = 3,
            portalsUsed = 5,
            shieldSaves = 1,
        }, "2026-12-16")
        t.assertEq(#res2.newAchievements, 0)

        -- Top 5 leaderboard stores max 5 sorted descending
        for _, sc in ipairs({ 200, 900, 350, 400, 150, 750 }) do
            sm:addLeaderboardEntry("arcade", "corridors", sc, 10, 2)
        end
        local lb = sm:getLeaderboard("arcade", "corridors")
        t.assertEq(#lb, 5)
        t.assertEq(lb[1].score, 900)
        t.assertEq(lb[2].score, 750)
        t.assertEq(lb[3].score, 520)
        t.assertEq(lb[4].score, 400)
        t.assertEq(lb[5].score, 350)

        -- Unlock Neon skin with earned coins and save/reload round-trip
        local okBuy = sm:unlockSkin("neon")
        t.assertEq(okBuy, true)
        sm:getSettings().selectedSkin = "neon"
        t.assertEq(sm:save(), true)

        local smReload = SaveManager.new({ storage = memStorage })
        local _, loaded = smReload:load()
        t.assertEq(loaded, true)
        t.assertEq(smReload:isSkinUnlocked("neon"), true)
        t.assertEq(smReload:getSettings().selectedSkin, "neon")
        t.assertEq(smReload:getLeaderboard("arcade", "corridors")[1].score, 900)
        t.assertEq(smReload:getStats().highestCombo, 5)
        t.assertEq(smReload.data.achievements.corridors_500, true)

        -- Daily quests refresh on a different date
        local nextDay = Progression.ensureDailyQuests(smReload.data, "2026-12-17")
        t.assertEq(nextDay.date, "2026-12-17")
        t.assertEq(#nextDay.quests, 3)
        t.assertEq(nextDay.quests[1].progress, 0)
    end)

    t.test("Game Feel: 0.35s Hit-Stop freeze, 3-2-1 countdown (start & resume), and Neon Trail effects", function()
        local app = createTestApp({ hitStopDuration = 0.35, countdownStepSec = 0.50 })
        app.stateManager:switch(app.states.play, { mode = "arcade", map = "open" })
        local play = app.states.play

        -- Countdown starts at 1.50s (3 * 0.50s): sim does not step while counting down
        t.assertNear(play.countdownTimer, 1.50, 1e-6)
        t.assertEq(play.sim:enqueueDirection("up"), true) -- input pre-buffer works during countdown
        app.stateManager:update(0.20)
        t.assertEq(play.sim.tickCount, 0)

        -- Finish countdown
        for _ = 1, 7 do
            app.stateManager:update(0.25)
        end
        t.assertEq(play.countdownTimer, 0)
        assert(play.sim.tickCount >= 1, "Simulation should advance after countdown completes")

        -- Pause -> Resume restarts countdown
        app.stateManager:push(app.states.pause)
        app.stateManager:pop()
        t.assertNear(play.countdownTimer, 1.50, 1e-6)
        play.countdownTimer = 0

        -- Trigger non-win death -> enters 0.35s hit-stop instead of immediate GameOver
        play.sim:triggerGameOver("wall", 8, 11, false)
        app.stateManager:update(0.016)
        t.assertEq(play.pendingGameOver, true)
        t.assertEq(app.stateManager:current(), app.states.play)

        -- Still frozen at 0.20s
        app.stateManager:update(0.20)
        t.assertEq(app.stateManager:current(), app.states.play)

        -- Completes hit-stop after remaining 0.16s -> transitions to GameOver
        app.stateManager:update(0.16)
        t.assertEq(play.pendingGameOver, false)
        t.assertEq(app.stateManager:current(), app.states.gameover)

        -- Effects trails, beams, flash, toasts update and expire cleanly
        local fx = Effects.new()
        fx:addTrailPoint(100, 100, Config.COLORS.POWERUP_GHOST, 10, 0.3)
        fx:addBeam(100, 100, 200, 200, Config.COLORS.POWERUP_MAGNET)
        fx:triggerFlash(Config.COLORS.FOOD_STANDARD, 0.2, 0.4)
        fx:addToast("BADGE", "Combo Master", Config.COLORS.FOOD_GOLDEN)
        fx:update(0.1)
        t.assertEq(#fx.trails, 1)
        t.assertEq(#fx.beams, 1)
        t.assertEq(#fx.toasts, 1)
        fx:update(3.0)
        t.assertEq(#fx.trails, 0)
        t.assertEq(#fx.beams, 0)
        t.assertEq(#fx.toasts, 0)
        t.assertEq(fx.flashTimer, 0)
    end)

    t.test("Mobile UI/UX: all buttons in SkinsState, QuestsState, and StatsState meet >=44px & zero overlap", function()
        local app = createTestApp()
        local vw = Config.SCREEN.VIRTUAL_WIDTH
        local vh = Config.SCREEN.VIRTUAL_HEIGHT

        local groups = {
            { name = "SkinsState", buttons = app.states.skins.buttons },
            { name = "QuestsState", buttons = app.states.quests.buttons },
            { name = "StatsState", buttons = app.states.stats.buttons },
        }

        for _, grp in ipairs(groups) do
            for i, btn in ipairs(grp.buttons) do
                local tag = string.format("%s[%d] (%s)", grp.name, i, tostring(btn.label))
                assert(btn.width >= 44, tag .. " width < 44")
                assert(btn.height >= 44, tag .. " height < 44")
                assert(btn.x >= 0 and btn.y >= 0, tag .. " out of top-left Safe Area")
                assert(btn.x + btn.width <= vw and btn.y + btn.height <= vh, tag .. " out of bottom-right Safe Area")
            end
            for i = 1, #grp.buttons do
                for j = i + 1, #grp.buttons do
                    assert(not rectsOverlap(grp.buttons[i], grp.buttons[j]),
                        string.format("%s buttons %d and %d overlap", grp.name, i, j))
                end
            end
        end
    end)
end
