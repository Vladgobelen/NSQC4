-- ============================================================================
-- NSQC4 / Quests / Field / Frame / Mouse / Dispatch
-- Одна логика: передача события всем зарегистрированным обработчикам
-- по цепочке, пока кто-то не вернёт true (поглотил).
--
--   DispatchMouse(self, button, event, overrideX, overrideY)
--     button — "LeftButton" | "RightButton" | "MiddleButton" | "WheelUp" | "WheelDown" | nil
--     event  — "down" | "up" | "wheel" | "move" | "leave"
-- ============================================================================

NSQC4.RegisterModule("quests", function()

    local QuestsField = NSQC4.QuestsFieldClass
    if not QuestsField then return end

    function QuestsField:DispatchMouse(button, event, overrideX, overrideY)
        local handlers = self._mouseHandlers
        if not handlers then return end

        local x, y
        if event == "leave" then
            x, y = nil, nil
        elseif overrideX ~= nil and overrideY ~= nil then
            x, y = overrideX, overrideY
        else
            x, y = self:CursorInFrame()
            if not x then return end
        end

        for _, fn in ipairs(handlers) do
            if fn(x, y, button, event) then return end
        end
    end

end, 392)
