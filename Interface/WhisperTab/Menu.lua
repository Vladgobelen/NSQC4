-- ============================================================================
-- NSQC4 / Interface / WhisperTab / Menu.lua
-- ЕДИНСТВЕННЫЙ источник пункта "В отдельную вкладку" в меню ника и друзей.
-- Защита от дублей: флаг на текущее открытие меню + проверка по тексту.
-- ============================================================================

NSQC4.RegisterModule("ui_whisper_tab", function()

    local WT = NSQC4.WhisperTab
    if not WT or not WT.Tabs then return end

    -- Флаг "пункт уже добавлен в текущее открытое меню".
    -- Сбрасывается, когда меню закрывается.
    local addedThisMenu = false

    local function ResetFlag()
        addedThisMenu = false
    end

    -- Сброс флага при закрытии любого дропдауна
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
        if not name or name == UNKNOWNOBJECT then return end
        if MenuHasEntry() then return end
        addedThisMenu = true
        UIDropDownMenu_AddButton({
            text = "В отдельную вкладку",
            notCheckable = 1,
            func = function()
                ResetFlag()
                WT.Tabs:Open(name)
            end,
        }, 1)
    end

    -- Меню ника в чате / ростере
    hooksecurefunc("UnitPopup_ShowMenu", function(dropdownMenu, which, unit, name)
        if which == "CHAT_ROSTER" or which == "FRIEND" then
            AddEntry(name)
        end
    end)

    -- Меню друзей (отдельный дропдаун)
    hooksecurefunc("FriendsFrame_ShowDropdown", function(name)
        AddEntry(name)
    end)

end, 7)