-- Yeni Nesil GLSL Shader Yöneticisi (Neon Bloom, Chromatic Aberration, Vignette & Cyber Grid)
-- Headless test modunda veya eski GPU'larda pcall ile güvenle devre dışı kalır (sıfır çökme).

local ShaderManager = {}
ShaderManager.__index = ShaderManager

local POST_PROCESS_GLSL = [[
extern number u_time;
extern number u_aberration;
extern number u_bloom;
extern vec2 u_texel;

vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen_coords) {
    // Chromatic Aberration (çarpışma / şok dalgası / tersine meyve anında RGB ayrışması)
    vec2 dir = uv - vec2(0.5, 0.5);
    vec2 offset = dir * u_aberration * 0.018;

    float r = Texel(tex, clamp(uv + offset, 0.0, 1.0)).r;
    float g = Texel(tex, uv).g;
    float b = Texel(tex, clamp(uv - offset, 0.0, 1.0)).b;
    vec3 base = vec3(r, g, b);

    // Hafif 4-yönlü Neon Bloom (parlak piksellere yumuşak hale)
    vec3 glow = vec3(0.0);
    if (u_bloom > 0.001) {
        vec2 step1 = u_texel * 2.5;
        vec2 step2 = u_texel * 5.0;
        vec3 s1 = Texel(tex, clamp(uv + vec2(step1.x, 0.0), 0.0, 1.0)).rgb;
        vec3 s2 = Texel(tex, clamp(uv - vec2(step1.x, 0.0), 0.0, 1.0)).rgb;
        vec3 s3 = Texel(tex, clamp(uv + vec2(0.0, step1.y), 0.0, 1.0)).rgb;
        vec3 s4 = Texel(tex, clamp(uv - vec2(0.0, step1.y), 0.0, 1.0)).rgb;
        vec3 d1 = Texel(tex, clamp(uv + vec2(step2.x, step2.y), 0.0, 1.0)).rgb;
        vec3 d2 = Texel(tex, clamp(uv + vec2(-step2.x, step2.y), 0.0, 1.0)).rgb;
        vec3 d3 = Texel(tex, clamp(uv + vec2(step2.x, -step2.y), 0.0, 1.0)).rgb;
        vec3 d4 = Texel(tex, clamp(uv + vec2(-step2.x, -step2.y), 0.0, 1.0)).rgb;

        vec3 avg = (s1 + s2 + s3 + s4 + d1 + d2 + d3 + d4) * 0.125;
        float lum = dot(avg, vec3(0.299, 0.587, 0.114));
        glow = avg * smoothstep(0.32, 0.92, lum) * u_bloom;
    }

    vec3 finalCol = base + glow;

    // Sinematik ince Vignette
    float dist = length(dir);
    float vig = 1.0 - smoothstep(0.45, 0.92, dist) * 0.28;
    finalCol *= vig;

    return vec4(finalCol, 1.0) * color;
}
]]

local CYBER_BG_GLSL = [[
extern number u_time;
extern number u_pulse;
extern vec2 u_resolution;

vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen_coords) {
    vec2 p = uv;
    // Yumuşak hareket eden neon ızgara dalgası
    vec2 grid = abs(fract(p * vec2(12.0, 22.0) - vec2(0.0, u_time * 0.12)) - 0.5);
    float line = smoothstep(0.47, 0.50, max(grid.x, grid.y));

    float wave = 0.5 + 0.5 * sin(p.y * 8.0 - u_time * 1.8 + p.x * 3.0);
    vec3 bg = vec3(0.042, 0.056, 0.092);
    vec3 cyanGlow = vec3(0.08, 0.42, 0.62) * line * (0.14 + 0.12 * wave + u_pulse * 0.16);
    vec3 magentaGlow = vec3(0.45, 0.10, 0.52) * smoothstep(0.65, 1.0, p.y) * (0.08 + u_pulse * 0.08);

    return vec4(bg + cyanGlow + magentaGlow, 1.0) * color;
}
]]

-- Kullanılmayan uniform'lar GLSL derleyicisince silinir; send() hata vermesin diye korumalı gönderim.
local function safeSend(shader, name, value)
    if shader and shader.hasUniform and shader:hasUniform(name) then
        shader:send(name, value)
    end
end

function ShaderManager.new()
    local self = setmetatable({
        enabled = false,
        postShader = nil,
        bgShader = nil,
        canvas = nil,
        canvasW = 0,
        canvasH = 0,
        time = 0,
        aberration = 0,
        bloomStrength = 0.34,
        pulse = 0,
    }, ShaderManager)
    self:load()
    return self
end

function ShaderManager:load()
    if not (love and love.graphics and love.graphics.newShader and love.graphics.newCanvas) then
        self.enabled = false
        return false
    end

    local okPost, post = pcall(love.graphics.newShader, POST_PROCESS_GLSL)
    if okPost and post then
        self.postShader = post
    end

    local okBg, bg = pcall(love.graphics.newShader, CYBER_BG_GLSL)
    if okBg and bg then
        self.bgShader = bg
    end

    self.enabled = (self.postShader ~= nil)
    if self.enabled then
        self:ensureCanvas()
    end
    return self.enabled
end

function ShaderManager:ensureCanvas()
    if not (love and love.graphics and love.graphics.newCanvas) then
        return false
    end
    local w, h = love.graphics.getDimensions()
    w = math.max(1, math.floor(w or 1))
    h = math.max(1, math.floor(h or 1))
    if self.canvas and self.canvasW == w and self.canvasH == h then
        return true
    end
    local ok, canvas = pcall(love.graphics.newCanvas, w, h)
    if ok and canvas then
        self.canvas = canvas
        self.canvasW = w
        self.canvasH = h
        return true
    end
    self.canvas = nil
    self.enabled = false
    return false
end

function ShaderManager:triggerAberration(strength)
    self.aberration = math.max(self.aberration, math.min(2.0, strength or 1.0))
end

function ShaderManager:triggerPulse(strength)
    self.pulse = math.max(self.pulse, math.min(1.5, strength or 0.8))
end

function ShaderManager:update(dt)
    if not dt or dt <= 0 then
        return
    end
    self.time = self.time + dt
    if self.aberration > 0 then
        self.aberration = math.max(0, self.aberration - dt * 3.8)
    end
    if self.pulse > 0 then
        self.pulse = math.max(0, self.pulse - dt * 2.2)
    end
end

function ShaderManager:drawCyberBackground(w, h)
    if not (love and love.graphics) then
        return
    end
    if self.bgShader then
        love.graphics.setShader(self.bgShader)
        safeSend(self.bgShader, "u_time", self.time)
        safeSend(self.bgShader, "u_pulse", self.pulse)
        safeSend(self.bgShader, "u_resolution", { w, h })
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.rectangle("fill", 0, 0, w, h)
        love.graphics.setShader()
    else
        love.graphics.setColor(0.055, 0.071, 0.110, 1.0)
        love.graphics.rectangle("fill", 0, 0, w, h)
    end
end

function ShaderManager:beginScene()
    if not (self.enabled and self.postShader and love and love.graphics) then
        return false
    end
    if not self:ensureCanvas() then
        return false
    end
    love.graphics.setCanvas(self.canvas)
    love.graphics.clear(0.04, 0.05, 0.07, 1.0)
    return true
end

function ShaderManager:endScene()
    if not (self.enabled and self.postShader and self.canvas and love and love.graphics) then
        return
    end
    love.graphics.setCanvas()
    love.graphics.setShader(self.postShader)
    safeSend(self.postShader, "u_time", self.time)
    safeSend(self.postShader, "u_aberration", self.aberration)
    safeSend(self.postShader, "u_bloom", self.bloomStrength)
    safeSend(self.postShader, "u_texel", { 1.0 / math.max(1, self.canvasW), 1.0 / math.max(1, self.canvasH) })
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(self.canvas, 0, 0)
    love.graphics.setShader()
end

return ShaderManager
