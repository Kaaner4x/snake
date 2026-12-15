-- Faz 3: Durum Yığını Yöneticisi (State Stack Manager)
-- Saf Lua (LÖVE bağımsız, birim test edilebilir)

local StateManager = {}
StateManager.__index = StateManager

function StateManager.new()
    return setmetatable({
        stack = {},
    }, StateManager)
end

function StateManager:current()
    return self.stack[#self.stack]
end

function StateManager:size()
    return #self.stack
end

function StateManager:clear()
    while #self.stack > 0 do
        local top = table.remove(self.stack)
        if top and top.exit then
            top:exit()
        end
    end
end

function StateManager:switch(state, params)
    assert(type(state) == "table", "StateManager:switch requires a state table")
    self:clear()
    self.stack[1] = state
    if state.enter then
        state:enter(params)
    end
end

function StateManager:push(state, params)
    assert(type(state) == "table", "StateManager:push requires a state table")
    local prev = self:current()
    if prev and prev.pause then
        prev:pause()
    end
    self.stack[#self.stack + 1] = state
    if state.enter then
        state:enter(params)
    end
end

function StateManager:pop(params)
    local top = table.remove(self.stack)
    if not top then
        return nil
    end
    if top.exit then
        top:exit()
    end
    local nextTop = self:current()
    if nextTop and nextTop.resume then
        nextTop:resume(params)
    end
    return top
end

function StateManager:update(dt)
    local top = self:current()
    if top and top.update then
        top:update(dt)
    end
end

function StateManager:draw()
    local count = #self.stack
    if count == 0 then
        return
    end

    -- En üstteki opak (tam ekran) durumdan başlayarak yukarı doğru çiz
    local startIndex = 1
    for i = count, 1, -1 do
        if self.stack[i].isOpaque then
            startIndex = i
            break
        end
    end

    for i = startIndex, count do
        local state = self.stack[i]
        if state and state.draw then
            state:draw()
        end
    end
end

function StateManager:resize(w, h)
    for i = 1, #self.stack do
        local state = self.stack[i]
        if state and state.resize then
            state:resize(w, h)
        end
    end
end

local FORWARDED_CALLBACKS = {
    "keypressed",
    "keyreleased",
    "mousepressed",
    "mousemoved",
    "mousereleased",
    "touchpressed",
    "touchmoved",
    "touchreleased",
    "focus",
    "lowmemory",
    "quit",
}

for _, methodName in ipairs(FORWARDED_CALLBACKS) do
    StateManager[methodName] = function(self, ...)
        local top = self:current()
        if top and top[methodName] then
            return top[methodName](top, ...)
        end
        return nil
    end
end

return StateManager
