-- ============================================================================
-- NSQC4 / Quests / Field / Border / Click
-- Одна логика: ПКМ по бордюру frame → ToggleBorderVisible().
--
-- ВАЖНО: вес 618 > 615 (Switcher/Mouse.lua) и > 468 (UI/Buttons/Mouse.lua)
-- и > 394 (Cells/Mouse.lua), чтобы срабатывать только по пустому бордюру.
--
-- ОТЛАДКА: [CLICK]. Отключить — CLICK_DEBUG = false.
-- ============================================================================

NSQC4.RegisterModule("quests", function()

    local CLICK_DEBUG = true
    local function dbg(...)
        if CLICK_DEBUG then print("|cffffaa00[CLICK]|r", ...) end
    end

    local field = NSQC4.Field
    if not field then
        print("|cffff0000[CLICK]|r NSQC4.Field == nil — обработчик не зарегистрирован")
        return
    end

    if type(field.AddMouseHandler) ~= "function" then
        print("|cffff0000[CLICK]|r field:AddMouseHandler == nil — Frame/Mouse.lua не загружен?")
        return
    end

    field:AddMouseHandler(function(x, y, button, event)
        if event ~= "down" then return false end
        if button ~= "RightButton" then return false end

        dbg(string.format("ПКМ по бордюру: x=%.1f y=%.1f", x or 0, y or 0))

        if type(field.ToggleBorderVisible) ~= "function" then
            print("|cffff0000[CLICK]|r field:ToggleBorderVisible == nil — Border/Visible.lua не загружен?")
            return false
        end

        local before = field:IsBorderVisible()
        field:ToggleBorderVisible()
        local after = field:IsBorderVisible()

        dbg(string.format("borderVisible: %s → %s", tostring(before), tostring(after)))

        return true
    end)

end, 618)
