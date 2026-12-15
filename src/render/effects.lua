-- Faz 3: Görsel Efektler İskeleti (Parçacıklar, Ekran Sarsıntısı, Yüzen Metinler)
-- Faz 4 Adım 6'da doldurulacak.

local Effects = {}
Effects.__index = Effects

function Effects.new()
    return setmetatable({
        shakeTimer = 0,
        shakeMagnitude = 0,
    }, Effects)
end

function Effects:clear()
    self.shakeTimer = 0
    self.shakeMagnitude = 0
end

function Effects:update(dt)
    if self.shakeTimer > 0 then
        self.shakeTimer = math.max(0, self.shakeTimer - dt)
    end
end

function Effects:draw()
    -- Faz 4'te parçacıklar ve yüzen metinler burada çizilecek
end

return Effects
