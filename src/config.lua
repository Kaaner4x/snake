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

    -- Özel Yem & Power-Up'lar (7 öğe: 5 temel + Mıknatıs + Kalkan)
    POWERUPS = {
        MAX_ACTIVE_ON_BOARD = 1,
        DEFAULT_BOARD_LIFETIME_SEC = DEFAULT_BOARD_LIFETIME_SEC,
        DEFAULT_WARNING_SEC = DEFAULT_WARNING_SEC,
        SPAWN_MIN_FOOD_INTERVAL = 4,
        SPAWN_MAX_FOOD_INTERVAL = 6,

        -- Deterministik ağırlıklı seçim için sabit sıra (pairs() hash sırasına bağlı kalmamak için)
        -- Ağırlık toplamı: shrink hariç 92, shrink dahil 100
        ITEM_ORDER = {
            "golden_food",
            "ghost",
            "slow",
            "magnet",
            "shield",
            "reverse_fruit",
            "frenzy_fruit",
            "poison_fruit",
            "double_score",
            "shrink",
        },

        ITEMS = {
            golden_food = {
                id = "golden_food",
                kind = "bonus_food",
                points = GOLDEN_FOOD_POINTS,
                growth = 1,
                boardLifetimeSec = 6.0,
                warningSec = DEFAULT_WARNING_SEC,
                spawnWeight = 16,
            },
            ghost = {
                id = "ghost",
                kind = "timed",
                durationSec = 5.0,
                warningSec = DEFAULT_WARNING_SEC,
                boardLifetimeSec = DEFAULT_BOARD_LIFETIME_SEC,
                expiryGraceMaxTicks = 3,
                spawnWeight = 12,
            },
            slow = {
                id = "slow",
                kind = "timed",
                durationSec = 6.0,
                warningSec = DEFAULT_WARNING_SEC,
                boardLifetimeSec = DEFAULT_BOARD_LIFETIME_SEC,
                speedMultiplier = SLOW_MULTIPLIER,
                spawnWeight = 10,
            },
            magnet = {
                id = "magnet",
                kind = "timed",
                durationSec = 6.0,
                warningSec = DEFAULT_WARNING_SEC,
                boardLifetimeSec = DEFAULT_BOARD_LIFETIME_SEC,
                radius = 2,
                spawnWeight = 10,
            },
            shield = {
                id = "shield",
                kind = "charge",
                invulnDurationSec = 1.0,
                boardLifetimeSec = DEFAULT_BOARD_LIFETIME_SEC,
                warningSec = DEFAULT_WARNING_SEC,
                spawnWeight = 10,
            },
            double_score = {
                id = "double_score",
                kind = "timed",
                durationSec = 8.0,
                warningSec = DEFAULT_WARNING_SEC,
                boardLifetimeSec = DEFAULT_BOARD_LIFETIME_SEC,
                scoreMultiplier = DOUBLE_SCORE_MULTIPLIER,
                spawnWeight = 8,
            },
            reverse_fruit = {
                id = "reverse_fruit",
                kind = "instant",
                points = 30,
                boardLifetimeSec = DEFAULT_BOARD_LIFETIME_SEC,
                warningSec = DEFAULT_WARNING_SEC,
                spawnWeight = 10,
            },
            frenzy_fruit = {
                id = "frenzy_fruit",
                kind = "instant",
                points = 25,
                spawnCount = 3,
                extraFoodLifetimeSec = 8.0,
                boardLifetimeSec = DEFAULT_BOARD_LIFETIME_SEC,
                warningSec = DEFAULT_WARNING_SEC,
                spawnWeight = 8,
            },
            poison_fruit = {
                id = "poison_fruit",
                kind = "timed",
                points = 60,
                durationSec = 4.0,
                energyBonus = 50,
                boardLifetimeSec = DEFAULT_BOARD_LIFETIME_SEC,
                warningSec = DEFAULT_WARNING_SEC,
                spawnWeight = 6,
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

    -- Aktif Yetenekler (Turbo Dash & Şok Dalgası)
    ABILITIES = {
        MAX_ENERGY = 100,
        FOOD_ENERGY = 20,
        GOLDEN_ENERGY = 35,
        RIVAL_KILL_ENERGY = 40,
        DASH = {
            cost = 35,
            durationSec = 1.6,
            speedMultiplier = 1.85,
        },
        SHOCKWAVE = {
            cost = 60,
            radius = 3,
            bossDamage = 2,
        },
    },

    -- Roguelite Seviye Atlama Kartları
    CARDS = {
        FOOD_PER_LEVEL_UP = 8,
        DRAFT_SIZE = 3,
    },

    -- Dinamik Harita Mekanikleri
    DYNAMIC_MAP = {
        SPEED_PAD_DURATION_SEC = 1.4,
        SPEED_PAD_MULTIPLIER = 1.45,
        SPEED_PAD_BONUS_POINTS = 10,
        ICE_SLIDE_MULTIPLIER = 1.30,
        BREAKABLE_POINTS = 15,
        LASER_OFF_SEC = 3.2,
        LASER_WARN_SEC = 1.2,
        LASER_ACTIVE_SEC = 1.8,
        STORM_INTERVAL_SEC = 22.0,
        STORM_WARN_SEC = 4.0,
        STORM_MAX_SHRINK = 3,
    },

    -- AI Rakip Yılanlar ve Boss
    AI_RIVAL = {
        INITIAL_LENGTH = 4,
        RESPAWN_DELAY_SEC = 8.0,
        KILL_POINTS = 60,
        MOVE_EVERY_TICKS = 1,
    },

    BOSS = {
        NAME = "MECHA SERPENT",
        MAX_HP = 6,
        IDLE_SEC = 3.0,
        WARN_SEC = 1.4,
        FIRE_SEC = 1.5,
        DEFEAT_POINTS = 300,
        CORE_DAMAGE = 1,
    },

    -- Işınlanma Portalları
    PORTALS = {
        ENABLED_BY_DEFAULT = true,
    },

    -- Zamanlama & Game Feel Sabitleri
    TIMING = {
        HIT_STOP_SEC = 0.35,
        COUNTDOWN_STEP_SEC = 0.55,
        TIME_ATTACK_START_SEC = 60.0,
        TIME_ATTACK_FOOD_BONUS_SEC = 2.0,
        TIME_ATTACK_GOLDEN_BONUS_SEC = 5.0,
    },

    -- Oyun Modları
    MODES = {
        classic = {
            id = "classic",
            label = "CLASSIC",
            powerupsEnabled = false,
            comboEnabled = false,
            obstaclesEnabled = false,
            portalsEnabled = false,
            defaultMap = "open",
        },
        arcade = {
            id = "arcade",
            label = "ARCADE",
            powerupsEnabled = true,
            comboEnabled = true,
            obstaclesEnabled = true,
            portalsEnabled = true,
            defaultMap = "open",
        },
        time_attack = {
            id = "time_attack",
            label = "TIME ATTACK",
            powerupsEnabled = true,
            comboEnabled = true,
            obstaclesEnabled = true,
            portalsEnabled = true,
            timedMode = true,
            defaultMap = "open",
        },
        zen = {
            id = "zen",
            label = "ZEN",
            powerupsEnabled = true,
            comboEnabled = true,
            obstaclesEnabled = true,
            portalsEnabled = true,
            zenMode = true,
            defaultMap = "open",
        },
        campaign = {
            id = "campaign",
            label = "CAMPAIGN",
            powerupsEnabled = true,
            comboEnabled = true,
            obstaclesEnabled = true,
            portalsEnabled = true,
            campaignMode = true,
            defaultMap = "open",
        },
    },

    -- Bölüm Modu (Campaign) Seviyeleri
    CAMPAIGN = {
        LEVELS = {
            { level = 1, name = "LEVEL 1: TRAINING", map = "open", targetFood = 10, baseSpeed = 6.5, portals = false, rivals = 0, boss = false, storm = false, rewardCoins = 40 },
            { level = 2, name = "LEVEL 2: CORNERS", map = "box", targetFood = 15, baseSpeed = 7.0, portals = true, rivals = 0, boss = false, storm = false, rewardCoins = 60 },
            { level = 3, name = "LEVEL 3: RIVAL HUNT", map = "corridors", targetFood = 20, baseSpeed = 7.5, portals = true, rivals = 1, boss = false, storm = false, rewardCoins = 80 },
            { level = 4, name = "LEVEL 4: STORM CROSS", map = "cross", targetFood = 25, baseSpeed = 8.0, portals = true, rivals = 1, boss = false, storm = true, rewardCoins = 100 },
            { level = 5, name = "LEVEL 5: MECHA BOSS", map = "open", targetFood = 30, baseSpeed = 8.4, portals = true, rivals = 1, boss = true, storm = false, rewardCoins = 200 },
        },
    },

    -- Yılan Skinleri & Renk Temaları
    SKIN_ORDER = { "classic", "neon", "ice", "fire", "rainbow", "retro" },
    SKINS = {
        classic = {
            id = "classic",
            name = "CLASSIC",
            desc = "Emerald Arcade",
            cost = 0,
            head = { 0.204, 0.827, 0.600, 1.0 },
            body = { 0.063, 0.725, 0.506, 1.0 },
            glow = { 0.204, 0.827, 0.600, 0.35 },
            accent = { 0.30, 0.92, 0.70, 1.0 },
            style = "smooth",
        },
        neon = {
            id = "neon",
            name = "NEON",
            desc = "Cyber Synthwave",
            cost = 100,
            head = { 0.133, 0.945, 0.980, 1.0 },
            body = { 0.925, 0.282, 0.600, 1.0 },
            glow = { 0.133, 0.945, 0.980, 0.50 },
            accent = { 0.925, 0.282, 0.600, 1.0 },
            style = "neon",
        },
        ice = {
            id = "ice",
            name = "ICE",
            desc = "Frozen Crystal",
            cost = 150,
            head = { 0.800, 0.960, 1.000, 1.0 },
            body = { 0.220, 0.741, 0.973, 1.0 },
            glow = { 0.490, 0.880, 1.000, 0.45 },
            accent = { 0.720, 0.940, 1.000, 1.0 },
            style = "crystal",
        },
        fire = {
            id = "fire",
            name = "FIRE",
            desc = "Blazing Ember",
            cost = 200,
            head = { 1.000, 0.840, 0.200, 1.0 },
            body = { 0.976, 0.340, 0.120, 1.0 },
            glow = { 1.000, 0.450, 0.100, 0.50 },
            accent = { 1.000, 0.650, 0.150, 1.0 },
            style = "fire",
        },
        rainbow = {
            id = "rainbow",
            name = "RAINBOW",
            desc = "Prismatic Wave",
            cost = 300,
            head = { 1.000, 0.400, 0.700, 1.0 },
            body = { 0.400, 0.800, 1.000, 1.0 },
            glow = { 0.850, 0.500, 1.000, 0.45 },
            accent = { 1.000, 0.850, 0.300, 1.0 },
            style = "rainbow",
        },
        retro = {
            id = "retro",
            name = "RETRO",
            desc = "8-Bit Phosphor",
            cost = 120,
            head = { 0.560, 0.980, 0.240, 1.0 },
            body = { 0.280, 0.760, 0.140, 1.0 },
            glow = { 0.450, 0.950, 0.200, 0.35 },
            accent = { 0.700, 1.000, 0.400, 1.0 },
            style = "retro",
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
        BACKGROUND     = { 0.055, 0.071, 0.110, 1.0 }, -- #0E121C (daha derin modern koyu zemin)
        BOARD_TILE_A   = { 0.086, 0.110, 0.165, 1.0 }, -- #161C2A
        BOARD_TILE_B   = { 0.102, 0.129, 0.192, 1.0 }, -- #1A2131
        BOARD_BORDER   = { 0.231, 0.320, 0.470, 1.0 }, -- #3B5278
        OBSTACLE       = { 0.340, 0.415, 0.535, 1.0 }, -- #576A88
        SNAKE_HEAD     = { 0.204, 0.827, 0.600, 1.0 }, -- #34D399
        SNAKE_BODY     = { 0.063, 0.725, 0.506, 1.0 }, -- #10B981
        FOOD_STANDARD  = { 0.957, 0.247, 0.369, 1.0 }, -- #F43F5E
        FOOD_GOLDEN    = { 0.984, 0.749, 0.141, 1.0 }, -- #FBBF24
        POWERUP_GHOST  = { 0.220, 0.741, 0.973, 1.0 }, -- #38BDF8
        POWERUP_SLOW   = { 0.655, 0.545, 0.980, 1.0 }, -- #A78BFA
        POWERUP_DOUBLE = { 0.984, 0.573, 0.235, 1.0 }, -- #FB923C
        POWERUP_SHRINK = { 0.957, 0.447, 0.714, 1.0 }, -- #F472B6
        POWERUP_MAGNET = { 0.980, 0.280, 0.520, 1.0 }, -- #FA4785
        POWERUP_SHIELD = { 0.320, 0.920, 0.960, 1.0 }, -- #52EBF5
        FRUIT_REVERSE  = { 0.080, 0.960, 0.780, 1.0 }, -- #14F5C7 (Tersine Meyve)
        FRUIT_FRENZY   = { 1.000, 0.420, 0.160, 1.0 }, -- #FF6B29 (Çılgın Meyve)
        FRUIT_POISON   = { 0.680, 0.220, 0.960, 1.0 }, -- #AD38F5 (Zehirli Meyve)
        ABILITY_DASH   = { 1.000, 0.720, 0.120, 1.0 }, -- #FFB81F
        ABILITY_BLAST  = { 0.180, 0.850, 1.000, 1.0 }, -- #2ED9FF
        RIVAL_HEAD     = { 0.980, 0.300, 0.250, 1.0 }, -- #FA4D40
        RIVAL_BODY     = { 0.780, 0.180, 0.240, 1.0 }, -- #C72E3D
        BOSS_HEAD      = { 1.000, 0.180, 0.450, 1.0 }, -- #FF2E73
        BOSS_BODY      = { 0.620, 0.140, 0.420, 1.0 }, -- #9E246B
        BOSS_CORE      = { 1.000, 0.900, 0.220, 1.0 }, -- #FFE638
        TILE_BREAKABLE = { 0.780, 0.460, 0.200, 1.0 }, -- #C77533
        TILE_SPEED     = { 0.160, 0.940, 0.540, 1.0 }, -- #29F08A
        TILE_ICE       = { 0.480, 0.860, 1.000, 1.0 }, -- #7ADBFF
        LASER_WARN     = { 1.000, 0.780, 0.150, 1.0 }, -- #FFC726
        LASER_BEAM     = { 1.000, 0.160, 0.300, 1.0 }, -- #FF294D
        STORM_ZONE     = { 0.560, 0.120, 0.720, 1.0 }, -- #8F1FB8
        PORTAL_A       = { 0.133, 0.827, 0.933, 1.0 }, -- #22D3EE (Cyan)
        PORTAL_B       = { 0.851, 0.275, 0.937, 1.0 }, -- #D946EF (Magenta)
        ACCENT_ZEN     = { 0.380, 0.880, 0.750, 1.0 },
        ACCENT_TIME    = { 0.984, 0.480, 0.235, 1.0 },
        ACCENT_CAMP    = { 0.720, 0.520, 0.980, 1.0 },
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
