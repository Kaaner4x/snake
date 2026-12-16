-- Faz 4 Gelişmiş Mekanikler, Haritalar, Power-Up'lar, Kombo, Efektler ve D-Pad Testleri

local Config = require("src.config")
local Simulation = require("src.game.simulation")
local Board = require("src.game.board")
local Levels = require("src.game.levels")
local FoodSpawner = require("src.game.food_spawner")
local Effects = require("src.render.effects")

local function placeStandardFoodAhead(sim)
    if sim.food then
        sim.board:setCell(sim.food.col, sim.food.row, Board.CELL.EMPTY)
    end
    local nx, ny = sim.snake:peekNextHead()
    sim.food = { col = nx, row = ny, kind = "standard" }
    sim.board:setCell(nx, ny, Board.CELL.FOOD)
    return nx, ny
end

local function placeBonusAhead(sim, id, lifetimeSec)
    if sim.bonusItem then
        sim:clearBonusFromBoard()
    end
    local nx, ny = sim.snake:peekNextHead()
    local def = Config.POWERUPS.ITEMS[id]
    local life = lifetimeSec or def.boardLifetimeSec or Config.POWERUPS.DEFAULT_BOARD_LIFETIME_SEC
    sim.bonusItem = {
        col = nx,
        row = ny,
        id = id,
        kind = def.kind,
        remainingSec = life,
        maxLifetimeSec = life,
        warningSec = def.warningSec or Config.POWERUPS.DEFAULT_WARNING_SEC,
    }
    sim.board:setCell(nx, ny, Board.CELL.POWERUP)
    return nx, ny
end

return function(t)
    t.test("Levels: all 4 V1.0 maps pass bounds, safe corridor, and BFS connectivity validation", function()
        for _, mapId in ipairs(Config.MAPS) do
            local ok, err = Levels.validate(mapId, Config.GRID.COLS, Config.GRID.ROWS)
            t.assertEq(ok, true, "Map " .. mapId .. " invalid: " .. tostring(err))
        end

        -- Döngüsel harita seçimi
        t.assertEq(Levels.getNextMapId("open"), "box")
        t.assertEq(Levels.getNextMapId("box"), "corridors")
        t.assertEq(Levels.getNextMapId("corridors"), "cross")
        t.assertEq(Levels.getNextMapId("cross"), "open")

        -- Harita engelleri board üzerine uygulanabilmeli
        local sim = Simulation.new({ mode = "arcade", map = "box", rng = function() return 1 end })
        t.assertEq(sim.map, "box")
        t.assertEq(sim.board:hasObstacle(3, 3), true)
        -- Başlangıç güvenlik koridoru boş olmalı
        for col = Config.SNAKE.SAFE_CORRIDOR_MIN_COL, Config.SNAKE.SAFE_CORRIDOR_MAX_COL do
            t.assertEq(sim.board:hasObstacle(col, Config.SNAKE.SAFE_CORRIDOR_ROW), false)
        end
    end)

    t.test("Classic mode: forces open map, disables combo and powerups", function()
        local sim = Simulation.new({
            mode = "classic",
            map = "cross",
            rng = function(a) return a end,
        })
        t.assertEq(sim.map, "open")
        t.assertEq(sim.board:hasObstacle(8, 4), false)

        -- 6 standart yem ye: kombo 1 kalmalı, bonusItem hiç doğmamalı
        for _ = 1, 6 do
            placeStandardFoodAhead(sim)
            t.assertEq(sim:step(), true)
            t.assertEq(sim.comboMultiplier, 1)
            t.assertEq(sim.comboTimer, 0)
            t.assertEq(sim.bonusItem, nil)
        end
        t.assertEq(sim.score, 60)
    end)

    t.test("Combo system: chains x1..x5 cap, resets on timeout, golden food chains without advancing standardFoodEaten", function()
        local sim = Simulation.new({
            mode = "arcade",
            map = "open",
            cols = 15,
            rows = 21,
            snake = { startCol = 3, startRow = 11, initialLength = 3, startDirection = "right" },
            rng = function(a) return a end,
        })

        -- 1. standart yem -> x1 (+10), comboTimer = 4.0
        placeStandardFoodAhead(sim)
        t.assertEq(sim:step(), true)
        t.assertEq(sim.comboMultiplier, 1)
        t.assertEq(sim.score, 10)
        t.assertNear(sim.comboTimer, Config.SCORING.COMBO_WINDOW_SEC, 1e-6)

        -- 2. standart yem -> x2 (+20), toplam 30
        placeStandardFoodAhead(sim)
        t.assertEq(sim:step(), true)
        t.assertEq(sim.comboMultiplier, 2)
        t.assertEq(sim.score, 30)

        -- 3. altın yem -> x3 (+150), toplam 180, standardFoodEaten hâlâ 2!
        placeBonusAhead(sim, "golden_food")
        t.assertEq(sim:step(), true)
        t.assertEq(sim.comboMultiplier, 3)
        t.assertEq(sim.score, 180)
        t.assertEq(sim.standardFoodEaten, 2)

        -- 4, 5, 6. yemler -> x4, x5, x5 (tavan 5)
        for _ = 1, 3 do
            placeStandardFoodAhead(sim)
            t.assertEq(sim:step(), true)
        end
        t.assertEq(sim.comboMultiplier, 5)

        -- Süre dolunca kombo x1'e sıfırlanmalı
        sim.comboTimer = 0.05
        sim:update(0.10)
        t.assertEq(sim.comboTimer, 0)
        t.assertEq(sim.comboMultiplier, 1)
    end)

    t.test("Dynamic speed curve: starts at 6.5, +0.5 per 5 foods, caps at 13.0, slow-mo multiplies 0.60", function()
        local sim = Simulation.new({ mode = "arcade", rng = function(a) return a end })
        t.assertNear(sim:getCellsPerSecond(), 6.5, 1e-6)

        sim.standardFoodEaten = 4
        t.assertNear(sim:getCellsPerSecond(), 6.5, 1e-6)

        sim.standardFoodEaten = 5
        t.assertNear(sim:getCellsPerSecond(), 7.0, 1e-6)

        sim.standardFoodEaten = 100
        t.assertNear(sim:getCellsPerSecond(), 13.0, 1e-6)

        sim.powerups:activate("slow")
        t.assertNear(sim:getCellsPerSecond(), 13.0 * 0.60, 1e-6)
    end)

    t.test("FoodSpawner: weighted pool excludes shrink below length 6 and includes it at length >= 6", function()
        -- Toplam ağırlık: golden(35) + ghost(20) + slow(20) + double(15) = 90 (len < 6), + shrink(10) = 100 (len >= 6)
        local maxRollSeen = 0
        local spawner = FoodSpawner.new(function(_, hi)
            maxRollSeen = hi
            return hi -- en son öğeyi seç
        end)

        local idShort = spawner:pickBonusId(5)
        t.assertEq(maxRollSeen, 90)
        t.assertEq(idShort, "double_score")

        local idLong = spawner:pickBonusId(6)
        t.assertEq(maxRollSeen, 100)
        t.assertEq(idLong, "shrink")
    end)

    t.test("Power-up spawn deferral (MAX_ACTIVE_ON_BOARD = 1) and board lifetime expiry", function()
        local sim = Simulation.new({
            mode = "arcade",
            snake = { startCol = 3, startRow = 11, initialLength = 3, startDirection = "right" },
            rng = function(a) return a end, -- eşik hep 4, ilk hücre, golden_food
        })

        -- 4 standart yem -> bonus doğmalı
        for _ = 1, 4 do
            placeStandardFoodAhead(sim)
            t.assertEq(sim:step(), true)
        end
        assert(sim.bonusItem ~= nil, "Bonus should spawn at threshold 4")
        local firstCol, firstRow = sim.bonusItem.col, sim.bonusItem.row
        t.assertEq(sim.board:getCell(firstCol, firstRow), Board.CELL.POWERUP)

        -- Haritada bonus varken 4 yem daha ye -> yeni bonus doğmamalı, mevcut korunmalı
        sim.snake:enqueueDirection("down")
        for _ = 1, 4 do
            placeStandardFoodAhead(sim)
            t.assertEq(sim:step(), true)
        end
        t.assertEq(sim.bonusItem.col, firstCol)
        t.assertEq(sim.bonusItem.row, firstRow)

        -- Bonusun harita ömrü dolunca tahtadan temizlenmeli
        sim.bonusItem.remainingSec = 0.05
        sim:update(0.10)
        t.assertEq(sim.bonusItem, nil)
        t.assertEq(sim.board:getCell(firstCol, firstRow), Board.CELL.EMPTY)

        -- Sonraki ilk standart yemde ertelenmiş bonus hemen doğmalı!
        placeStandardFoodAhead(sim)
        t.assertEq(sim:step(), true)
        assert(sim.bonusItem ~= nil, "Deferred bonus must spawn on first standard food after slot clears")
    end)

    t.test("Power-up effects: double_score refresh (no stack), slow refresh, and shrink minLength guard", function()
        local sim = Simulation.new({
            mode = "arcade",
            snake = { startCol = 5, startRow = 11, initialLength = 5, startDirection = "right" },
            rng = function(a) return a end,
        })

        -- double_score al + puan kontrolü
        placeBonusAhead(sim, "double_score")
        t.assertEq(sim:step(), true)
        t.assertEq(sim.powerups:isActive("double_score"), true)
        t.assertNear(sim.powerups:getRemaining("double_score"), 8.0, 1e-6)

        -- Süre azalsın, tekrar alınınca stack değil tam 8.0s'ye refresh olmalı
        sim.powerups:update(3.0)
        t.assertNear(sim.powerups:getRemaining("double_score"), 5.0, 1e-6)
        placeBonusAhead(sim, "double_score")
        t.assertEq(sim:step(), true)
        t.assertNear(sim.powerups:getRemaining("double_score"), 8.0, 1e-6)

        -- double_score aktifken standart yem -> 10 * 1 * 2 = 20
        placeStandardFoodAhead(sim)
        t.assertEq(sim:step(), true)
        t.assertEq(sim.score, 20)

        -- shrink: uzunluk 6 iken 3 keser -> 3
        t.assertEq(sim.snake:getLength(), 6)
        placeBonusAhead(sim, "shrink")
        t.assertEq(sim:step(), true)
        t.assertEq(sim.snake:getLength(), 3)

        -- shrink: uzunluk zaten 3 iken 0 keser -> minLength=3 korunur
        placeBonusAhead(sim, "shrink")
        t.assertEq(sim:step(), true)
        t.assertEq(sim.snake:getLength(), 3)
    end)

    t.test("Ghost expiry grace: survives when exiting obstacle within 3 ticks, dies if still on obstacle after 3 ticks", function()
        -- Senaryo 1: Süre engel üstünde biter, sonraki tick'te güvenli hücreye çıkar -> hayatta kalır
        local sim1 = Simulation.new({
            mode = "arcade",
            cols = 10,
            rows = 5,
            snake = { startCol = 3, startRow = 3, initialLength = 3, startDirection = "right" },
            rng = function(a) return a end,
        })
        sim1.board:setObstacle(4, 3, true)
        sim1.powerups:activate("ghost")
        t.assertEq(sim1:step(), true) -- baş (4,3) engel üstünde
        t.assertEq(sim1.board:hasObstacle(4, 3), true)

        -- Ghost süresini bitir -> ghostGraceActive devreye girmeli
        sim1.powerups.active.ghost = 0.05
        sim1:update(0.10) -- tickDuration ~0.1538, yani step() çalışmaz, sadece ghost biter
        t.assertEq(sim1.powerups:isActive("ghost"), false)
        t.assertEq(sim1.ghostGraceActive, true)

        -- Sonraki adım (5,3) güvenli hücre -> grace kapanır ve hayatta kalır
        t.assertEq(sim1:step(), true)
        t.assertEq(sim1.isGameOver, false)
        t.assertEq(sim1.ghostGraceActive, false)

        -- Senaryo 2: 3 ardışık engel hücresi -> 3. grace tick'inde hâlâ engel üstünde -> Game Over!
        local sim2 = Simulation.new({
            mode = "arcade",
            cols = 10,
            rows = 5,
            snake = { startCol = 3, startRow = 3, initialLength = 3, startDirection = "right" },
            rng = function(a) return a end,
        })
        sim2.board:setObstacle(4, 3, true)
        sim2.board:setObstacle(5, 3, true)
        sim2.board:setObstacle(6, 3, true)
        sim2.board:setObstacle(7, 3, true)
        sim2.powerups:activate("ghost")
        t.assertEq(sim2:step(), true) -- baş (4,3) engel üstünde

        sim2.powerups.active.ghost = 0.05
        sim2:update(0.10)
        t.assertEq(sim2.ghostGraceActive, true)

        t.assertEq(sim2:step(), true)  -- grace tick 1 -> (5,3) engel
        t.assertEq(sim2.isGameOver, false)
        t.assertEq(sim2:step(), true)  -- grace tick 2 -> (6,3) engel
        t.assertEq(sim2.isGameOver, false)
        t.assertEq(sim2:step(), false) -- grace tick 3 -> (7,3) engel -> Game Over!
        t.assertEq(sim2.isGameOver, true)
        t.assertEq(sim2.endReason, "obstacle")
    end)

    t.test("Full lifecycle stress: 10 consecutive Menu -> Play -> Pause -> Resume -> GameOver -> PlayAgain cycles reset cleanly", function()
        local StateManager = require("src.core.state_manager")
        local Input = require("src.core.input")
        local SaveManager = require("src.core.save_manager")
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
        app.input = Input.new({ controlMode = "dpad" })
        app.stateManager = StateManager.new()
        app.states = {
            menu = MenuState.new(app),
            play = PlayState.new(app),
            pause = PauseState.new(app),
            gameover = GameOverState.new(app),
            settings = SettingsState.new(app),
        }

        app.saveManager:getSettings().controlMode = "dpad"
        app.saveManager:getSettings().selectedMode = "arcade"
        app.saveManager:getSettings().selectedMap = "corridors"
        app.stateManager:switch(app.states.menu)

        for cycle = 1, 10 do
            app.states.menu.playBtn.onClick()
            t.assertEq(app.stateManager:current(), app.states.play)
            local sim = app.states.play.sim
            t.assertEq(sim.mode, "arcade")
            t.assertEq(sim.map, "corridors")
            t.assertEq(sim.score, 0)
            t.assertEq(sim.comboMultiplier, 1)
            t.assertEq(sim.comboTimer, 0)
            t.assertEq(sim.accumulator, 0)
            t.assertEq(sim.snake:getQueueLength(), 0)
            t.assertEq(sim.ghostGraceActive, false)

            -- D-Pad dokunma ile yön kuyruklama
            local upBtn = app.states.play.hud.dpadButtons[1]
            app.stateManager:touchpressed("p1", upBtn.x + 10, upBtn.y + 10)
            app.stateManager:touchreleased("p1", upBtn.x + 10, upBtn.y + 10)
            t.assertEq(sim.snake:getQueueLength(), 1)

            -- HUD Pause butonuna tıkla -> PauseState
            local pauseBtn = app.states.play.hud.pauseBtn
            app.stateManager:mousepressed(pauseBtn.x + 10, pauseBtn.y + 10, 1)
            app.stateManager:mousereleased(pauseBtn.x + 10, pauseBtn.y + 10, 1)
            t.assertEq(app.stateManager:current(), app.states.pause)

            -- Devam Et -> PlayState
            app.states.pause.buttons[1].onClick()
            t.assertEq(app.stateManager:current(), app.states.play)

            -- Power-up ve kombo kirlet, ardından GameOver tetikle
            sim.powerups:activate("ghost")
            sim.comboMultiplier = 4
            sim.comboTimer = 3.0
            sim.score = cycle * 10
            sim:triggerGameOver("wall", 8, 11, false)
            app.stateManager:update(0.016)
            t.assertEq(app.stateManager:current(), app.states.gameover)

            -- Tekrar Oyna -> temiz sıfırlama + harita korunumu
            app.states.gameover.buttons[1].onClick()
            t.assertEq(app.stateManager:current(), app.states.play)
            t.assertEq(app.states.play.sim.map, "corridors")
            t.assertEq(app.states.play.sim.score, 0)
            t.assertEq(app.states.play.sim.powerups:isActive("ghost"), false)

            -- Ana Menü'ye dön
            app.stateManager:switch(app.states.menu)
        end
    end)

    t.test("Effects: shake, rings, and floating texts update and clear safely in headless mode", function()
        local fx = Effects.new()
        fx:triggerShake(0.2, 6)
        fx:emitRing(100, 200, Config.COLORS.FOOD_GOLDEN, 40)
        fx:addFloatingText(100, 200, "+50", Config.COLORS.FOOD_GOLDEN)

        fx:update(0.1)
        local dx, dy = fx:getShakeOffset()
        assert(type(dx) == "number" and type(dy) == "number")
        t.assertEq(#fx.rings, 1)
        t.assertEq(#fx.floatingTexts, 1)

        fx:update(1.0)
        t.assertEq(#fx.rings, 0)
        t.assertEq(#fx.floatingTexts, 0)
        local dx2, dy2 = fx:getShakeOffset()
        t.assertEq(dx2, 0)
        t.assertEq(dy2, 0)
    end)

    t.test("Ghost expiry grace on own body: survives exiting within 3 ticks, dies with 'self' on tick 3", function()
        -- Senaryo 1: Hayalet modunda kendi gövdesinin üstünde süre biter, 1 tick sonra boş hücreye çıkar -> hayatta kalır
        local sim1 = Simulation.new({
            mode = "arcade",
            cols = 10,
            rows = 10,
            snake = { startCol = 5, startRow = 5, initialLength = 6, startDirection = "right" },
            rng = function(a) return a end,
        })
        -- Yılanı kendi gövdesiyle çakışacak şekilde konumlandır: baş (5,5), gövde (5,5) dahil
        sim1.board:clear()
        sim1.snake.segments = {
            { col = 5, row = 5 }, -- head
            { col = 5, row = 6 },
            { col = 6, row = 6 },
            { col = 6, row = 5 },
            { col = 5, row = 5 }, -- başla çakışan gövde segmenti
            { col = 4, row = 5 },
        }
        sim1.snake.direction = "up"
        for _, seg in ipairs(sim1.snake.segments) do
            sim1.board:addSnakeSegment(seg.col, seg.row)
        end
        sim1.powerups:activate("ghost")
        sim1.powerups.active.ghost = 0.05
        sim1:update(0.10) -- ghost biter, head (5,5) snakeCount==2 -> grace aktif
        t.assertEq(sim1.ghostGraceActive, true)

        -- Yukarı (5,4) boş hücreye çık -> grace kapanır, hayatta kalır
        t.assertEq(sim1:step(), true)
        t.assertEq(sim1.isGameOver, false)
        t.assertEq(sim1.ghostGraceActive, false)

        -- Senaryo 2: 3 tick boyunca hep kendi gövdesinin üstünde ilerlerse 3. tick'te 'self' ile ölür
        local sim2 = Simulation.new({
            mode = "arcade",
            cols = 10,
            rows = 10,
            snake = { startCol = 2, startRow = 5, initialLength = 6, startDirection = "right" },
            rng = function(a) return a end,
        })
        sim2.board:clear()
        sim2.snake.segments = {
            { col = 2, row = 5 }, -- head
            { col = 2, row = 6 },
            { col = 3, row = 5 }, -- tick 1 hedefi (gövde)
            { col = 4, row = 5 }, -- tick 2 hedefi (gövde)
            { col = 5, row = 5 }, -- tick 3 hedefi (gövde)
            { col = 2, row = 5 }, -- başla çakışan segment
            { col = 6, row = 5 },
            { col = 7, row = 5 },
            { col = 8, row = 5 },
        }
        sim2.snake.direction = "right"
        for _, seg in ipairs(sim2.snake.segments) do
            sim2.board:addSnakeSegment(seg.col, seg.row)
        end
        sim2.powerups:activate("ghost")
        sim2.powerups.active.ghost = 0.05
        sim2:update(0.10)
        t.assertEq(sim2.ghostGraceActive, true)

        t.assertEq(sim2:step(), true)  -- grace tick 1 -> (3,5) gövde
        t.assertEq(sim2.isGameOver, false)
        t.assertEq(sim2:step(), true)  -- grace tick 2 -> (4,5) gövde
        t.assertEq(sim2.isGameOver, false)
        t.assertEq(sim2:step(), false) -- grace tick 3 -> (5,5) gövde -> Game Over (self)
        t.assertEq(sim2.isGameOver, true)
        t.assertEq(sim2.endReason, "self")
    end)

    t.test("MenuState: clicking locked MAP button in classic mode preserves arcade map preference", function()
        local StateManager = require("src.core.state_manager")
        local Input = require("src.core.input")
        local SaveManager = require("src.core.save_manager")
        local AudioManager = require("src.core.audio_manager")
        local MenuState = require("src.states.menu_state")

        local files = {}
        local app = {}
        app.saveManager = SaveManager.new({
            storage = {
                read = function(p) return files[p], files[p] and nil or "not_found" end,
                write = function(p, c) files[p] = c; return true end,
            },
        })
        app.saveManager:load()
        app.audioManager = AudioManager.new()
        app.input = Input.new()
        app.stateManager = StateManager.new()
        app.states = { menu = MenuState.new(app) }

        app.saveManager:getSettings().selectedMode = "arcade"
        app.saveManager:getSettings().selectedMap = "corridors"
        app.stateManager:switch(app.states.menu)

        -- Classic moda geç, kilitli MAP butonuna tıkla, tekrar Arcade moda dön
        app.states.menu.modeBtn.onClick()
        t.assertEq(app.saveManager:getSettings().selectedMode, "classic")
        app.states.menu.mapBtn.onClick()
        app.states.menu.modeBtn.onClick()
        t.assertEq(app.saveManager:getSettings().selectedMode, "arcade")
        t.assertEq(app.saveManager:getSettings().selectedMap, "corridors")
        t.assertEq(app.states.menu.mapBtn.label, "MAP: CORRIDORS")
    end)

    t.test("Edge cases: shrink with pendingGrowth > 0 and golden_food on double_score expiry tick", function()
        -- shrink + pendingGrowth > 0
        local sim = Simulation.new({
            mode = "arcade",
            snake = { startCol = 6, startRow = 11, initialLength = 6, startDirection = "right" },
            rng = function(a) return a end,
        })
        sim.snake:addGrowth(2)
        placeBonusAhead(sim, "shrink")
        t.assertEq(sim:step(), true)
        -- 6 + 1 (pendingGrowth tüketildi) = 7 -> shrink -3 = 4
        t.assertEq(sim.snake:getLength(), 4)
        t.assertEq(sim.snake.pendingGrowth, 1)
        -- Board snake segment sayacı yılan uzunluğu ile birebir uyumlu olmalı
        local boardSnakeTotal = 0
        for r = 1, sim.board.rows do
            for c = 1, sim.board.cols do
                boardSnakeTotal = boardSnakeTotal + sim.board:getSnakeCount(c, r)
            end
        end
        t.assertEq(boardSnakeTotal, sim.snake:getLength())

        -- golden_food + double_score aynı update(dt) çağrısında süre bitişi
        local sim2 = Simulation.new({
            mode = "arcade",
            snake = { startCol = 4, startRow = 11, initialLength = 3, startDirection = "right" },
            rng = function(a) return a end,
        })
        sim2.powerups:activate("double_score")
        sim2.powerups.active.double_score = 0.05
        placeBonusAhead(sim2, "golden_food")
        local tick = sim2:getTickDuration()
        sim2:update(tick + 0.01) -- double_score önce biter, ardından step() golden_food yer -> 50 * 1 * 1 = 50
        t.assertEq(sim2.powerups:isActive("double_score"), false)
        t.assertEq(sim2.score, 50)
        t.assertEq(sim2.isGameOver, false)
    end)
end
