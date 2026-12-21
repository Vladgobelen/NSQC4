-- ============================================================================
-- NSQC4 / Quests / Field / Frame / Mouse / Setup
-- Одна логика: навесить скрипты мыши (Down / Up / Wheel / Leave / Move)
-- на frame. Все они сводятся к DispatchMouse.
--
-- Зависит от: Register.lua (уже создан API), Cursor.lua, Dispatch.lua.
-- Не создаёт frame — его создаёт Frame/Create.lua.
-- ============================================================================

NSQC4.RegisterModule("quests", function()

    local QuestsField = NSQC4.QuestsFieldClass
    if not QuestsField then return end

    function QuestsField:SetupMouse()
        local f = self.frame
        if not f or f._mouseSetup then return end
        f._mouseSetup = true

        f:EnableMouse(true)
        f:EnableMouseWheel(true)

        f:SetScript("OnMouseDown", function(_, button)
            self:DispatchMouse(button, "down")
        end)

        f:SetScript("OnMouseUp", function(_, button)
            self:DispatchMouse(button, "up")
        end)

        f:SetScript("OnMouseWheel", function(_, delta)
            self:DispatchMouse(delta > 0 and "WheelUp" or "WheelDown", "wheel")
        end)

        local lastX, lastY
        local isInside = false

        local function NotifyLeave()
            if isInside or lastX ~= nil then
                isInside = false
                lastX, lastY = nil, nil
                self:DispatchMouse(nil, "leave")
            end
        end

        f:SetScript("OnLeave", NotifyLeave)
        f:SetScript("OnHide", NotifyLeave)

        -- OnUpdate в WoW выполняется только когда f:IsShown() == true
        f:SetScript("OnUpdate", function()
            local x, y = self:CursorInFrame()
            if not x or not y then
                NotifyLeave()
                return
            end

            local w, h = f:GetWidth(), f:GetHeight()
            if x < 0 or x > w or y < 0 or y > h then
                NotifyLeave()
                return
            end

            isInside = true
            if x ~= lastX or y ~= lastY then
                lastX, lastY = x, y
                self:DispatchMouse(nil, "move", x, y)
            end
        end)
    end

end, 393)
