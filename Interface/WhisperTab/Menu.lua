-- ============================================================================
-- NSQC4 / Interface / WhisperTab / Menu.lua
-- ЕДИНСТВЕННЫЙ источник пункта "В отдельную вкладку" в меню ника и друзей.
-- ============================================================================

NSQC4.RegisterModule("ui_whisper_tab", function()

    local WT = NSQC4.WhisperTab
    if not WT or not WT.Tabs then return end

    local addedThisMenu = false

    local function ResetFlag()
        addedThisMenu = false
    end

    hooksecurefunc("CloseDropDownMenus", ResetFlag)

    local function MenuHasEntry()
        if addedThisMenu then return true end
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
        if type(name) ~= "string" or name == "" or name == UNKNOWNOBJECT then return end
        if MenuHasEntry() then return end
        addedThisMenu = true

        local info = UIDropDownMenu_CreateInfo()
        info.text = "В отдельную вкладку"
        info.notCheckable = 1
        info.func = function()
            ResetFlag()
            DEFAULT_CHAT_FRAME:AddMessage("|cff00ff00[WT] CLICKED name=|r" .. tostring(name) .. " type=" .. type(name))
            -- ВАЖНО: точка, не двоеточие. Иначе первым аргументом уйдёт WT.Tabs.
            WT.Tabs.Open(name)
        end
        UIDropDownMenu_AddButton(info, 1)

        if DropDownList1 then
            UIDropDownMenu_Refresh(DropDownList1)
        end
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