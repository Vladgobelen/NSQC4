-- ============================================================================
-- NSQC4 / Interface / WhisperTab / Menu.lua
-- Пункт "В отдельную вкладку" в меню ника и в меню друзей.
-- ============================================================================

NSQC4.RegisterModule("ui_whisper_tab", function()

    local WT = NSQC4.WhisperTab
    if not WT or not WT.Tabs then return end

    local function AddEntry(name)
        if not name or name == UNKNOWNOBJECT then return end
        UIDropDownMenu_AddButton({
            text = "В отдельную вкладку",
            notCheckable = 1,
            func = function() WT.Tabs:Open(name) end,
        }, 1)
    end

    hooksecurefunc("UnitPopup_ShowMenu", function(dropdownMenu, which, unit, name)
        if which == "CHAT_ROSTER" or which == "FRIEND" then
            AddEntry(name)
        end
    end)
    hooksecurefunc("FriendsFrame_ShowDropdown", function(name)
        AddEntry(name)
    end)

end, 7)