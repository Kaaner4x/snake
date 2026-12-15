-- Headless test runner yapılandırması: lovec tests
function love.conf(t)
    t.identity = "advanced_snake_tests"
    t.modules.window = false
    t.modules.graphics = false
    t.modules.audio = false
    t.modules.sound = false
    t.modules.physics = false
    t.modules.joystick = false
    t.modules.mouse = false
    t.modules.touch = false
    t.modules.video = false
end
