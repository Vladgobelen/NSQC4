-- ============================================================================
-- NSQC4 / Interface / WhisperTab / TabClose.lua
-- ПКМ по вкладке чата → пункт "Закрыть вкладку" в контекстном меню.
-- ============================================================================

NSQC4.RegisterModule("ui_whisper_tab", function()

    local WT = NSQC4.WhisperTab
    if not WT then return end

    local CurrentTabToClose = nil

    StaticPopupDialogs["NSQC4_CONFIRM_CLOSE_TAB"] = {
        text = "Закрыть вкладку «%s»?",
        button1 = "Да",
        button2 = "Нет",
        OnAccept = function(self, data)
            if data then FCF_Close(data) end
        end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3,
    }

    local function GetTabIndex(chatFrame)
        for i = 1, NUM_CHAT_WINDOWS do
            if _G["ChatFrame"..i] == chatFrame then return i end
        end
        return nil
    end

    local function AddButtonToDropDown()
        if not (DropDownList1 and DropDownList1:IsShown() and CurrentTabToClose) then return end

        local idx = GetTabIndex(CurrentTabToClose)
        if not idx or idx == 1 then return end

        for i = 1, (UIDROPDOWNMENU_MAXBUTTONS or 30) do
            local btn = _G["DropDownList1Button"..i]
            if btn and btn:IsShown() then
                local text = _G["DropDownList1Button"..i.."Text"] or _G["DropDownList1Button"..i.."NormalText"]
                if text and text:GetText() == "Закрыть вкладку" then
                    return
                end
            end
        end

        local info = UIDropDownMenu_CreateInfo()
        info.text = "Закрыть вкладку"
        info.notCheckable = true
        info.func = function()
            local tab = CurrentTabToClose
            local n = GetTabIndex(tab)
            local tabName = tab and tab.name or ("ChatFrame"..tostring(n))
            local frameToClose = n and _G["ChatFrame"..n]

            CloseDropDownMenus()

            if frameToClose then
                StaticPopup_Show("NSQC4_CONFIRM_CLOSE_TAB", tabName, nil, frameToClose)
            end
        end
        UIDropDownMenu_AddButton(info, 1)
        UIDropDownMenu_Refresh(DropDownList1)
    end

    local function HookTabsForClose()
        for i = 1, NUM_CHAT_WINDOWS do
            local chatFrame = _G["ChatFrame"..i]
            local tab = _G["ChatFrame"..i.."Tab"]

            if chatFrame and tab and not tab._nsqc4Hooked then
                tab._nsqc4Hooked = true
                tab:HookScript("OnMouseUp", function(self, button)
                    if button == "RightButton" then
                        CurrentTabToClose = chatFrame

                        local f = CreateFrame("Frame")
                        local ticks = 0
                        f:SetScript("OnUpdate", function(self2, elapsed)
                            ticks = ticks + 1
                            AddButtonToDropDown()
                            if ticks > 10 then
                                self2:SetScript("OnUpdate", nil)
                            end
                        end)
                    end
                end)
            end
        end
    end

    local eventFrame = CreateFrame("Frame")
    eventFrame:RegisterEvent("PLAYER_LOGIN")
    eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
    eventFrame:SetScript("OnEvent", HookTabsForClose)

end, 8)