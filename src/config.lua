-- Faz 2: Kesinleştirilmiş GDD Sabitleri (Tek Gerçeklik Kaynağı)
-- Saf Lua (LÖVE bağımsız, LuaJIT / Lua 5.1 uyumlu)
-- Referans: docs/gdd.md

local VIRTUAL_WIDTH = 540
local VIRTUAL_HEIGHT = 960

local CELL_SIZE = 32
local GRID_COLS = 15
local GRID_ROWS = 21

local BOARD_WIDTH = GRID_COLS * CELL_SIZE           -- 480
local BOARD_HEIGHT = GRID_ROWS * CELL_SIZE          -- 672
local BOARD_X = (VIRTUAL_WIDTH - BOARD_WIDTH) / 2   -- 30
local HUD_HEIGHT = 120
local BOARD_Y = HUD_HEIGHT                          -- 120
local CONTROLS_Y = BOARD_Y + BOARD_HEIGHT           -- 792
local CONTROLS_HEIGHT = VIRTUAL_HEIGHT - CONTROLS_Y -- 168

-- Paylaşılan oyun dengesi sabitleri (çift tanımlamayı önlemek için tek kaynak)
local GOLDEN_FOOD_POINTS = 50
local SLOW_MULTIPLIER = 0.60
local DOUBLE_SCORE_MULTIPLIER = 2
local DEFAULT_BOARD_LIFETIME_SEC = 8.0
local DEFAULT_WARNING_SEC = 1.5

local Config = {
    IDENTITY = "advanced_snake",
    VERSION = "0.1.0",
    DEBUG = false,
    DEFAULT_MODE = "arcade",

    -- Ekran ve Yerleşim (Portrait 9:16)
    SCREEN = {
        ORIENTATION = "portrait",
        VIRTUAL_WIDTH = VIRTUAL_WIDTH,
        VIRTUAL_HEIGHT = VIRTUAL_HEIGHT,
    },

    LAYOUT = {
        HUD = {
            x = 0,
            y = 0,
            width = VIRTUAL_WIDTH,
            height = HUD_HEIGHT,
        },
        BOARD = {
            x = BOARD_X,
            y = BOARD_Y,
            width = BOARD_WIDTH,
            height = BOARD_HEIGHT,
        },
        CONTROLS = {
            x = 0,
            y = CONTROLS_Y,
            width = VIRTUAL_WIDTH,
            height = CONTROLS_HEIGHT,
        },
    },

    -- Izgara (1-tabanlı koordinat sistemi)
    GRID = {
        COLS = GRID_COLS,
        ROWS = GRID_ROWS,
        CELL_SIZE = CELL_SIZE,
        TOTAL_CELLS = GRID_COLS * GRID_ROWS,
    },

    -- Yılan ve Hareket
    SNAKE = {
        INITIAL_LENGTH = 3,
        MIN_LENGTH = 3,
        START_COL = 8,
        START_ROW = 11,
        START_DIRECTION = "right",
        SAFE_CORRIDOR_MIN_COL = 6,
        SAFE_CORRIDOR_MAX_COL = 11,
        SAFE_CORRIDOR_ROW = 11,
        INPUT_QUEUE_MAX = 2,
    },

    -- Sabit Mantık Adımı ve Dinamik Zorluk
    SPEED = {
        MAX_DT = 0.25,
        BASE_CELLS_PER_SEC = 6.5,
        STEP_CELLS_PER_SEC = 0.5,
        FOOD_PER_SPEED_STEP = 5,
        MAX_CELLS_PER_SEC = 13.0,
        SLOW_MULTIPLIER = SLOW_MULTIPLIER,
    },

    -- Puanlama ve Kombo
    SCORING = {
        STANDARD_FOOD_POINTS = 10,
        GOLDEN_FOOD_POINTS = GOLDEN_FOOD_POINTS,
        COMBO_WINDOW_SEC = 4.0,
        COMBO_MAX = 5,
        DOUBLE_SCORE_MULTIPLIER = DOUBLE_SCORE_MULTIPLIER,
    },

    -- V1.0 İlk 5 Özel Yem & Power-Up
    POWERUPS = {
        MAX_ACTIVE_ON_BOARD = 1,
        DEFAULT_BOARD_LIFETIME_SEC = DEFAULT_BOARD_LIFETIME_SEC,
        DEFAULT_WARNING_SEC = DEFAULT_WARNING_SEC,
        SPAWN_MIN_FOOD_INTERVAL = 4,
        SPAWN_MAX_FOOD_INTERVAL = 6,

        -- Deterministik ağırlıklı seçim için sabit sıra (pairs() hash sırasına bağlı kalmamak için)
        ITEM_ORDER = { "golden_food", "ghost", "slow", "double_score", "shrink" },

        ITEMS = {
            golden_food = {
                id = "golden_food",
                kind = "bonus_food",
                points = GOLDEN_FOOD_POINTS,
                growth = 1,
                boardLifetimeSec = 6.0,
                warningSec = DEFAULT_WARNING_SEC,
                spawnWeight = 35,
            },
            ghost = {
                id = "ghost",
                kind = "timed",
                durationSec = 5.0,
                warningSec = DEFAULT_WARNING_SEC,
                boardLifetimeSec = DEFAULT_BOARD_LIFETIME_SEC,
                expiryGraceMaxTicks = 3,
                spawnWeight = 20,
            },
            slow = {
                id = "slow",
                kind = "timed",
                durationSec = 6.0,
                warningSec = DEFAULT_WARNING_SEC,
                boardLifetimeSec = DEFAULT_BOARD_LIFETIME_SEC,
                speedMultiplier = SLOW_MULTIPLIER,
                spawnWeight = 20,
            },
            double_score = {
                id = "double_score",
                kind = "timed",
                durationSec = 8.0,
                warningSec = DEFAULT_WARNING_SEC,
                boardLifetimeSec = DEFAULT_BOARD_LIFETIME_SEC,
                scoreMultiplier = DOUBLE_SCORE_MULTIPLIER,
                spawnWeight = 15,
            },
            shrink = {
                id = "shrink",
                kind = "instant",
                segmentsRemoved = 3,
                minSnakeLengthToSpawn = 6,
                boardLifetimeSec = DEFAULT_BOARD_LIFETIME_SEC,
                spawnWeight = 10,
            },
        },
    },

    -- Oyun Modları (V1.0)
    MODES = {
        classic = {
            id = "classic",
            powerupsEnabled = false,
            comboEnabled = false,
            obstaclesEnabled = false,
            defaultMap = "open",
        },
        arcade = {
            id = "arcade",
            powerupsEnabled = true,
            comboEnabled = true,
            obstaclesEnabled = true,
            defaultMap = "open",
        },
    },

    -- V1.0 Harita Kimlikleri
    MAPS = { "open", "box", "corridors", "cross" },

    -- Mobil Kontroller
    CONTROLS = {
        DEFAULT_MODE = "swipe",
        MODES = { "swipe", "dpad" },
        SWIPE_THRESHOLD_PX = 30,
    },

    -- Görsel Renk Paleti (0..1 RGBA, LÖVE 11.x standardı)
    COLORS = {
        BACKGROUND     = { 0.078, 0.098, 0.137, 1.0 }, -- #141923
        BOARD_TILE_A   = { 0.106, 0.133, 0.188, 1.0 }, -- #1B2230
        BOARD_TILE_B   = { 0.122, 0.153, 0.216, 1.0 }, -- #1F2737
        BOARD_BORDER   = { 0.231, 0.290, 0.396, 1.0 }, -- #3B4A65
        OBSTACLE       = { 0.392, 0.455, 0.545, 1.0 }, -- #64748B
        SNAKE_HEAD     = { 0.204, 0.827, 0.600, 1.0 }, -- #34D399
        SNAKE_BODY     = { 0.063, 0.725, 0.506, 1.0 }, -- #10B981
        FOOD_STANDARD  = { 0.957, 0.247, 0.369, 1.0 }, -- #F43F5E
        FOOD_GOLDEN    = { 0.984, 0.749, 0.141, 1.0 }, -- #FBBF24
        POWERUP_GHOST  = { 0.220, 0.741, 0.973, 1.0 }, -- #38BDF8
        POWERUP_SLOW   = { 0.655, 0.545, 0.980, 1.0 }, -- #A78BFA
        POWERUP_DOUBLE = { 0.984, 0.573, 0.235, 1.0 }, -- #FB923C
        POWERUP_SHRINK = { 0.957, 0.447, 0.714, 1.0 }, -- #F472B6
        TEXT_PRIMARY   = { 0.945, 0.961, 0.976, 1.0 }, -- #F1F5F9
        TEXT_MUTED     = { 0.580, 0.639, 0.722, 1.0 }, -- #94A3B8
    },
}

-- LuaJIT / Lua 5.1 uyumlu yazım hatası koruması:
-- pairs / ipairs / # davranışını bozmadan çalışma zamanında yeni anahtar eklenmesini engeller.
local READONLY_NEWINDEX_MT = {
    __newindex = function(_, key)
        error("Config is read-only; cannot add key: " .. tostring(key), 2)
    end,
}

local function lockNewKeys(tbl)
    for _, v in pairs(tbl) do
        if type(v) == "table" then
            lockNewKeys(v)
        end
    end
    setmetatable(tbl, READONLY_NEWINDEX_MT)
end

lockNewKeys(Config)

return Config
