-- ============================================================================
-- NSQC4 / Interface / WhisperTab / Menu.lua
-- Пункт "В отдельную вкладку" в меню друзей.
-- Меню ника (CHAT_ROSTER) обрабатывается в Tabs.lua (единый источник).
-- ============================================================================

NSQC4.RegisterModule("ui_whisper_tab", function()

    local WT = NSQC4.WhisperTab
    if not WT or not WT.Tabs then return end

    local function AlreadyAdded()
        for i = 1, (UIDROPDOWNMENU_MAXBUTTONS or 30) do
            local btn = _G["DropDownList1Button"..i]
            if btn and btn:IsShown() then
                local text = _G["DropDownList1Button"..i.."Text"] or _G["DropDownList1Button"..i.."NormalText"]
                if text and text:GetText() == "В отдельную вкладку" then
                    return true
                end
            end
        end
        return false
    end

    local function AddEntry(name)
        if not name or name == UNKNOWNOBJECT then return end
        if AlreadyAdded() then return end
        UIDropDownMenu_AddButton({
            text = "В отдельную вкладку",
            notCheckable = 1,
            func = function() WT.Tabs:Open(name) end,
        }, 1)
    end

    hooksecurefunc("FriendsFrame_ShowDropdown", function(name)
        AddEntry(name)
    end)

end, 7)