-- Faz 3 Fixed Timestep ve Simülasyon Birim Testleri

local Simulation = require("src.game.simulation")
local Board = require("src.game.board")

return function(t)
    t.test("Simulation Fixed Timestep: clamps large dt and keeps alpha in [0, 1]", function()
        local sim = Simulation.new({
            rng = function() return 1 end,
        })
        -- 5 saniyelik dev sıçrama 0.25s'ye kırpılmalı (6.5 cells/s -> 0.25s'de en fazla 1 tick)
        local steps = sim:update(5.0)
        t.assertEq(steps, 1)
        assert(sim.alpha >= 0 and sim.alpha <= 1, "alpha out of bounds: " .. tostring(sim.alpha))
    end)

    t.test("Simulation: wall collision ends game cleanly and resets fully", function()
        local sim = Simulation.new({
            cols = 5,
            rows = 5,
            snake = { startCol = 4, startRow = 3, initialLength = 3, startDirection = "right" },
            rng = function() return 1 end,
        })
        -- 1. adım -> (5, 3)
        t.assertEq(sim:step(), true)
        t.assertEq(sim.isGameOver, false)
        -- 2. adım -> (6, 3) duvar!
        t.assertEq(sim:step(), false)
        t.assertEq(sim.isGameOver, true)
        t.assertEq(sim.endReason, "wall")

        sim:reset()
        t.assertEq(sim.isGameOver, false)
        t.assertEq(sim.score, 0)
        t.assertEq(sim.accumulator, 0)
        t.assertEq(sim.tickCount, 0)
    end)

    t.test("Simulation: tail-tip vacancy rule allows chasing own tail when not growing", function()
        -- 2x2 tahtada 4 segmentli tam döngü: baş kuyruğun boşalacak hücresine girer
        local sim = Simulation.new({
            cols = 3,
            rows = 2,
            snake = { startCol = 2, startRow = 1, initialLength = 1, startDirection = "down" },
            rng = function() return 1 end,
        })
        sim.board:clear()
        sim.snake.segments = {
            { col = 2, row = 1 }, -- baş (aşağı bakıyor -> (2,2))
            { col = 1, row = 1 },
            { col = 1, row = 2 },
            { col = 2, row = 2 }, -- kuyruk ucu
        }
        sim.snake.direction = "down"
        sim.snake.pendingGrowth = 0
        for _, seg in ipairs(sim.snake.segments) do
            sim.board:setCell(seg.col, seg.row, Board.CELL.SNAKE)
        end
        sim.food = { col = 3, row = 1, kind = "standard" }
        sim.board:setCell(3, 1, Board.CELL.FOOD)

        -- Büyüme yokken kuyruk ucuna giriş hayatta kalmalı
        t.assertEq(sim:step(), true)
        t.assertEq(sim.isGameOver, false)
        t.assertEq(sim.snake:getHead().col, 2)
        t.assertEq(sim.snake:getHead().row, 2)

        -- Büyüme varken kuyruk ucuna giriş çarpışma olmalı
        sim.snake.direction = "left"
        sim.snake.pendingGrowth = 1
        t.assertEq(sim:step(), false)
        t.assertEq(sim.isGameOver, true)
        t.assertEq(sim.endReason, "self")
    end)

    t.test("Simulation: triggers win state instead of infinite loop when board fills", function()
        local sim = Simulation.new({
            cols = 4,
            rows = 1,
            snake = { startCol = 3, startRow = 1, initialLength = 3, startDirection = "right" },
            rng = function() return 1 end,
        })
        -- Tek boş hücre (4, 1) yem olarak doğmuş olmalı
        t.assertEq(sim.food.col, 4)
        t.assertEq(sim.food.row, 1)

        -- Yemi yiyince 4/4 hücre dolar -> kazanma durumu
        t.assertEq(sim:step(), true)
        t.assertEq(sim.isWon, true)
        t.assertEq(sim.isGameOver, true)
        t.assertEq(sim.endReason, "won")
        t.assertEq(sim.food, nil)
    end)

    t.test("Simulation: ghost mode preserves obstacles and overlapping snake cells", function()
        local sim = Simulation.new({
            cols = 7,
            rows = 3,
            snake = { startCol = 3, startRow = 2, initialLength = 3, startDirection = "right" },
            rng = function() return 1 end,
        })
        -- (4, 2) hücresine engel koy (yem oradaysa taşı)
        if sim.food and sim.food.col == 4 and sim.food.row == 2 then
            sim.board:setCell(4, 2, Board.CELL.EMPTY)
            sim.food = { col = 1, row = 1, kind = "standard" }
            sim.board:setCell(1, 1, Board.CELL.FOOD)
        end
        sim.board:setObstacle(4, 2, true)
        t.assertEq(sim.board:hasObstacle(4, 2), true)

        -- Ghost aktifken engelden geç -> 4 adım sonra kuyruk engeli terk edince engel hâlâ WALL olmalı
        sim.powerups:activate("ghost")
        for _ = 1, 4 do
            t.assertEq(sim:step(), true)
            t.assertEq(sim.isGameOver, false)
            t.assertEq(sim.board:hasObstacle(4, 2), true)
        end
        t.assertEq(sim.board:getCell(4, 2), Board.CELL.WALL)

        -- Ghost aktifken kendi üstüne binme: aynı hücrede 2 segment varken biri ayrılınca hücre SNAKE kalmalı
        sim.board:addSnakeSegment(5, 2) -- suni çakışma (count = 2)
        t.assertEq(sim.board:getSnakeCount(5, 2), 2)
        sim.board:removeSnakeSegment(5, 2)
        t.assertEq(sim.board:getSnakeCount(5, 2), 1)
        t.assertEq(sim.board:getCell(5, 2), Board.CELL.SNAKE)
    end)

    t.test("Simulation: ignores NaN or nil dt safely", function()
        local sim = Simulation.new({
            rng = function() return 1 end,
        })
        t.assertEq(sim:update(0 / 0), 0)
        t.assertEq(sim:update(nil), 0)
        t.assertEq(sim.accumulator, 0)
        t.assertEq(sim.alpha, 0)
    end)
end
