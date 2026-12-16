-- Faz 5: Yazı Tipi Yöneticisi (FontManager)
-- Türkçe karakter destekli .ttf fontu love.load() içinde bir kez yükler ve önbelleğe alır.
-- Performans kuralı: love.draw() içinde asla love.graphics.newFont() çağrılmaz.

local FontManager = {}
FontManager.__index = FontManager

FontManager.DEFAULT_FONT_PATH = "assets/fonts/cascadia_mono.ttf"

FontManager.SIZES = {
    title = 34,
    heading = 22,
    button = 18,
    body = 15,
    small = 12,
}

function FontManager.new(fontPath)
    return setmetatable({
        fontPath = fontPath or FontManager.DEFAULT_FONT_PATH,
        fonts = {},
        loadedFromFile = false,
        isLoaded = false,
    }, FontManager)
end

function FontManager:load()
    self.fonts = {}
    self.loadedFromFile = false
    self.isLoaded = false

    if not (love and love.graphics and love.graphics.newFont) then
        return false
    end

    local hasFile = love.filesystem and love.filesystem.getInfo and love.filesystem.getInfo(self.fontPath) ~= nil

    for name, size in pairs(FontManager.SIZES) do
        local font = nil
        if hasFile then
            local ok, loaded = pcall(love.graphics.newFont, self.fontPath, size)
            if ok and loaded then
                font = loaded
                self.loadedFromFile = true
            end
        end
        if not font then
            local ok, fallback = pcall(love.graphics.newFont, size)
            if ok and fallback then
                font = fallback
            end
        end
        if font then
            self.fonts[name] = font
        end
    end

    if self.fonts.body and love.graphics.setFont then
        love.graphics.setFont(self.fonts.body)
    end

    self.isLoaded = next(self.fonts) ~= nil
    return self.isLoaded
end

function FontManager:get(name)
    return self.fonts[name] or self.fonts.body
end

function FontManager:set(name)
    if not (love and love.graphics and love.graphics.setFont) then
        return nil
    end
    local font = self:get(name)
    if font then
        love.graphics.setFont(font)
    end
    return font
end

return FontManager
