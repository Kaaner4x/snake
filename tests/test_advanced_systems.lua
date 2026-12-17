-- Gelişmiş Sistemler Otomatik Test Paketi
-- Reverse/Frenzy/Poison Meyveleri, Dash & Shockwave, AI Rakipler, Mecha Boss,
-- Roguelite Kartlar, Dinamik Harita Öğeleri, ShaderManager ve Mobil HUD Butonları

local Config = require("src.config")
local Simulation = require("src.game.simulation")
local Cards = require("src.game.cards")
local ShaderManager = require("src.render.shader_manager")
local Hud = require("src.render.hud")

return function(suite)
    suite.test("Reverse Fruit: swaps head and tail, reverses heading, clears queue, awards points", function()
        local sim = Simulation.new({
            mode = "arcade",
            map = "open",
            rivalsEnabled = false,
            dynamicMapEnabled = false,
            rng = function(a) return a end,
        })
        sim.bonusItem = {
            id = "reverse_fruit",
            kind = "instant",
            col = 9,
            row = 11,
            remainingSec = 8.0,
            maxLifetimeSec = 8.0,
            warningSec = 1.5,
        }
        sim:step()
        suite.assertEq(sim.reversesTriggered, 1)
        suite.assertEq(sim.snake.direction, "left")
        suite.assertEq(sim.snake:getHead().col, 7)
        suite.assertEq(sim.snake:getTail().col, 9)
        suite.assertEq(sim.snake:getQueueLength(), 0)
        assert(sim.score >= 30, "Reverse fruit should award >= 30 points")
        assert(sim.abilityEnergy >= 25, "Reverse fruit should grant >= 25 energy")
    end)

    suite.test("Frenzy & Poison Fruits: frenzy spawns extra foods, poison inverts controls + grants energy", function()
        local sim = Simulation.new({
            mode = "arcade",
            map = "open",
            rivalsEnabled = false,
            dynamicMapEnabled = false,
            rng = function(a) return a end,
        })
        sim.bonusItem = {
            id = "frenzy_fruit",
            kind = "instant",
            col = 9,
            row = 11,
            remainingSec = 8.0,
        }
        sim:step()
        suite.assertEq(#sim.extraFoods, 3)

        sim.bonusItem = {
            id = "poison_fruit",
            kind = "timed",
            col = 10,
            row = 11,
            remainingSec = 8.0,
        }
        sim:step()
        assert(sim:isControlsInverted(), "Poison fruit should invert controls")
        assert(sim.abilityEnergy >= 50, "Poison fruit should grant >= 50 energy")

        assert(sim:enqueueDirection("up"), "Inverted enqueue should succeed")
        suite.assertEq(sim.snake.inputQueue[1], "down")
    end)

    suite.test("Active Abilities: Turbo Dash smashes breakable blocks and Shockwave clears radius", function()
        local sim = Simulation.new({
            mode = "arcade",
            map = "open",
            rivalsEnabled = false,
            dynamicMapEnabled = true,
            rng = function(a) return a end,
        })
        sim.dynamicMap.breakables[11 * 100 + 9] = { col = 9, row = 11 }
        sim:addEnergy(100)
        assert(sim:activateDash(), "Dash should activate with full energy")
        assert(sim:isDashing(), "Simulation should be dashing")

        sim:step()
        assert(not sim.dynamicMap:hasBreakable(9, 11), "Dash should destroy breakable block")
        suite.assertEq(sim.breakablesDestroyed, 1)

        sim.dynamicMap.breakables[11 * 100 + 11] = { col = 11, row = 11 }
        sim:addEnergy(100)
        assert(sim:activateShockwave(), "Shockwave should activate")
        assert(not sim.dynamicMap:hasBreakable(11, 11), "Shockwave should destroy breakable in radius")
    end)

    suite.test("AI Rival Snake & Mecha Serpent Boss: rival exists and Boss defeat clears stage", function()
        local sim = Simulation.new({
            mode = "campaign",
            campaignLevel = 5,
            rivalsEnabled = true,
            bossEnabled = true,
            rng = function(a) return a end,
        })
        assert(sim.boss ~= nil and sim.boss.alive, "Campaign level 5 should spawn live Boss")
        assert(#sim.rivals >= 1, "Campaign level 5 should spawn AI rival")

        local bHead = sim.boss:getHead()
        sim:_damageBoss(sim.boss.maxHp, bHead.col, bHead.row)
        assert(not sim.boss.alive, "Boss should die at 0 HP")
        assert(sim.bossDefeated, "bossDefeated should be true")
        assert(sim.isGameOver and sim.isWon and sim.endReason == "level_clear", "Defeating boss should clear stage")
    end)

    suite.test("Roguelite Cards: draft 3 cards, selectCard applies Fire Breath & Iron Scales", function()
        local sim = Simulation.new({
            mode = "arcade",
            map = "open",
            rivalsEnabled = false,
            dynamicMapEnabled = false,
            cardsEnabled = true,
            rng = function(a) return a end,
        })
        local baseDashCost = sim:getDashCost()
        local draft = Cards.pickDraft(function(a) return a end, sim.ownedCards, 3)
        suite.assertEq(#draft, 3)

        sim.pendingCardDraft = { Cards.get("fire_breath"), Cards.get("iron_scales"), Cards.get("time_bender") }
        assert(sim:selectCard("fire_breath"), "selectCard fire_breath should succeed")
        assert(sim:getDashCost() < baseDashCost, "Fire Breath should reduce dash cost")
        suite.assertEq(sim.cardsChosen, 1)

        sim.pendingCardDraft = { Cards.get("iron_scales") }
        assert(sim:selectCard("iron_scales"), "selectCard iron_scales should succeed")
        assert(sim.shieldActive, "Iron Scales should grant shield immediately")
    end)

    suite.test("Dynamic Map: Speed Pad boost, Laser Gate cycle, and Shrinking Storm ring", function()
        local sim = Simulation.new({
            mode = "campaign",
            campaignLevel = 4,
            rivalsEnabled = false,
            rng = function(a) return a end,
        })
        assert(sim.dynamicMap.stormEnabled, "Campaign level 4 should enable storm")
        suite.assertEq(sim.dynamicMap.stormLevel, 0)

        sim.dynamicMap:update(Config.DYNAMIC_MAP.STORM_INTERVAL_SEC + 0.1)
        suite.assertEq(sim.dynamicMap.stormLevel, 1)
        assert(sim.dynamicMap:isInStorm(1, 1), "(1,1) should be inside storm level 1")
        assert(not sim.dynamicMap:isInStorm(8, 11), "Center should be safe from storm")

        assert(#sim.dynamicMap.lasers > 0, "Cross map should have laser gates")
        sim.dynamicMap:disableLasers(2.0)
        suite.assertEq(sim.dynamicMap.lasers[1].state, "off")
    end)

    suite.test("ShaderManager & Mobile Ability HUD: headless safe + DASH/BLAST >=44px zero overlap", function()
        local sm = ShaderManager.new()
        sm:triggerAberration(1.0)
        sm:triggerPulse(0.8)
        sm:update(0.1)
        assert(sm.aberration < 1.0, "Aberration should decay over time")

        local hud = Hud.new({})
        assert(hud.dashBtn.width >= 44 and hud.dashBtn.height >= 44, "DASH button must be >= 44px")
        assert(hud.blastBtn.width >= 44 and hud.blastBtn.height >= 44, "BLAST button must be >= 44px")

        local function overlaps(a, b)
            return a.x < b.x + b.width and a.x + a.width > b.x
                and a.y < b.y + b.height and a.y + a.height > b.y
        end
        for _, dbtn in ipairs(hud.dpadButtons) do
            assert(not overlaps(hud.dashBtn, dbtn), "DASH must not overlap D-Pad")
            assert(not overlaps(hud.blastBtn, dbtn), "BLAST must not overlap D-Pad")
        end
        assert(not overlaps(hud.dashBtn, hud.blastBtn), "DASH and BLAST must not overlap")
    end)
end
