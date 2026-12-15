-- Faz 3 Yılan ve Input Queue Birim Testleri

local Snake = require("src.game.snake")

return function(t)
    t.test("Snake: starts with 3 segments at (8,11),(7,11),(6,11) facing right", function()
        local snake = Snake.new()
        t.assertEq(snake:getLength(), 3)
        t.assertEq(snake.direction, "right")
        t.assertEq(snake.segments[1].col, 8)
        t.assertEq(snake.segments[1].row, 11)
        t.assertEq(snake.segments[2].col, 7)
        t.assertEq(snake.segments[3].col, 6)
    end)

    t.test("Snake InputQueue: prevents 180-degree self-turn and executes clean U-turn", function()
        local snake = Snake.new() -- facing right
        -- Zıt yön doğrudan reddedilir
        t.assertEq(snake:enqueueDirection("left"), false)
        -- Aynı yön reddedilir
        t.assertEq(snake:enqueueDirection("right"), false)

        -- Hızlı Yukarı + Sol (U-dönüşü) iki ardışık tick'e kuyruklanır
        t.assertEq(snake:enqueueDirection("up"), true)
        t.assertEq(snake:enqueueDirection("left"), true)
        -- Kuyruk kapasitesi (2) dolunca 3. girdi reddedilir
        t.assertEq(snake:enqueueDirection("down"), false)
        t.assertEq(snake:getQueueLength(), 2)

        -- 1. tick: yukarı döner
        t.assertEq(snake:consumeDirection(), "up")
        t.assertEq(snake:getQueueLength(), 1)
        -- 2. tick: sola döner
        t.assertEq(snake:consumeDirection(), "left")
        t.assertEq(snake:getQueueLength(), 0)
    end)

    t.test("Snake InputQueue: rejects duplicate or opposite of last queued direction", function()
        local snake = Snake.new() -- facing right
        t.assertEq(snake:enqueueDirection("up"), true)
        t.assertEq(snake:enqueueDirection("up"), false)
        t.assertEq(snake:enqueueDirection("down"), false)
        t.assertEq(snake:getQueueLength(), 1)
    end)
end
