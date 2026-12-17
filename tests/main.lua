-- Otomatik Birim Test Çalıştırıcısı (lovec tests)
-- Proje kökünü package.path içine ekler ve tüm test dosyalarını çalıştırır.

local function setupPaths()
    local base = love.filesystem.getSourceBaseDirectory()
    package.path = base .. "/?.lua;" .. base .. "/?/init.lua;" .. package.path
end

local function createSuite()
    local passed = 0
    local failed = 0
    local failures = {}

    local function test(name, fn)
        local ok, err = pcall(fn)
        if ok then
            passed = passed + 1
            print("[PASS] " .. name)
        else
            failed = failed + 1
            failures[#failures + 1] = { name = name, err = tostring(err) }
            print("[FAIL] " .. name .. "\n       " .. tostring(err))
        end
    end

    local function assertEq(actual, expected, msg)
        if actual ~= expected then
            error(string.format(
                "%s (expected: %s, actual: %s)",
                msg or "Assertion failed",
                tostring(expected),
                tostring(actual)
            ), 2)
        end
    end

    local function assertNear(actual, expected, eps, msg)
        eps = eps or 1e-6
        if math.abs(actual - expected) > eps then
            error(string.format(
                "%s (expected: %s +/- %s, actual: %s)",
                msg or "Assertion failed",
                tostring(expected),
                tostring(eps),
                tostring(actual)
            ), 2)
        end
    end

    return {
        test = test,
        assertEq = assertEq,
        assertNear = assertNear,
        summary = function()
            print(string.format("\n=== TEST SUMMARY: %d passed, %d failed ===", passed, failed))
            return failed == 0
        end,
    }
end

function love.load()
    setupPaths()
    local suite = createSuite()

    local modules = {
        "tests.test_architecture",
        "tests.test_snake",
        "tests.test_simulation",
        "tests.test_mechanics",
        "tests.test_assets_ui",
        "tests.test_boost_features",
        "tests.test_advanced_systems",
    }

    for _, modName in ipairs(modules) do
        local register = require(modName)
        register(suite)
    end

    local allPassed = suite.summary()
    love.event.quit(allPassed and 0 or 1)
end
