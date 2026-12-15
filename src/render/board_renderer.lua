-- Faz 3: Izgara ve Yem Çizim Katmanı (BoardRenderer)
-- Yalnızca görselleştirme yapar; oyun mantığı barındırmaz.

local Config = require("src.config")
local Board = require("src.game.board")

local BoardRenderer = {}
BoardRenderer.__index = BoardRenderer

function BoardRenderer.new()
    return setmetatable({}, BoardRenderer)
end

function BoardRenderer:draw(board, food)
    local layout = Config.LAYOUT.BOARD
    local cellSize = Config.GRID.CELL_SIZE

    for row = 1, board.rows do
        for col = 1, board.cols do
            local x = layout.x + (col - 1) * cellSize
            local y = layout.y + (row - 1) * cellSize
            local isEven = ((col + row) % 2) == 0

            love.graphics.setColor(isEven and Config.COLORS.BOARD_TILE_A or Config.COLORS.BOARD_TILE_B)
            love.graphics.rectangle("fill", x, y, cellSize, cellSize)

            if board:hasObstacle(col, row) then
                love.graphics.setColor(Config.COLORS.OBSTACLE)
                love.graphics.rectangle("fill", x + 2, y + 2, cellSize - 4, cellSize - 4, 4, 4)
            end
        end
    end

    if food then
        local fx = layout.x + (food.col - 1) * cellSize
        local fy = layout.y + (food.row - 1) * cellSize
        local pad = 5
        love.graphics.setColor(Config.COLORS.FOOD_STANDARD)
        love.graphics.rectangle("fill", fx + pad, fy + pad, cellSize - pad * 2, cellSize - pad * 2, 6, 6)
    end

    love.graphics.setColor(Config.COLORS.BOARD_BORDER)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", layout.x, layout.y, layout.width, layout.height)
end

return BoardRenderer
