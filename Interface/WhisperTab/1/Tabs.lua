-- ============================================================================
-- NSQC4 / Interface / WhisperTab / Tabs.lua
-- Создание вкладок, хук на клик, меню ПКМ по нику.
-- + восстановление фильтров/групп для существующих "Шепот: X"
-- + при открытии вкладки сразу открывается /w X в этой вкладке
-- + DeleteFromChat / SetVisible для окна настроек
-- ============================================================================

NSQC4.RegisterModule("ui_whisper_tab", function()

    local WT = NSQC4.WhisperTab
    if not WT then
        DEFAULT_CHAT_FRAME:AddMessage("|cffff0000[WT-TABS]|r Tabs: WT == nil")
        return
    end
    local GetBaseName = WT.GetBaseName
    local PlayHistory = WT.PlayHistory

    local function FindTabByName(playerName)
        local tabName = "Шепот: " .. GetBaseName(playerName)
        for i = 1, NUM_CHAT_WINDOWS do
            local f = _G["ChatFrame"..i]
            if f and f.name and f.name:lower() == tabName then
                return f
            end
        end
        return nil
    end

    local function InstallFilters(chatFrame, baseName)
        if chatFrame._nsqc4FilterInstalled then return end
        chatFrame._nsqc4FilterInstalled = true

        ChatFrame_AddMessageEventFilter("CHAT_MSG_WHISPER", function(self, event, msg, author, ...)
            if self ~= chatFrame then return false end
            if GetBaseName(author) == baseName then return false end
            return true
        end)
        ChatFrame_AddMessageEventFilter("CHAT_MSG_WHISPER_INFORM", function(self, event, msg, author, ...)
            if self ~= chatFrame then return false end
            return false
        end)
    end

    local function EnsureMessageGroups(chatFrame)
        if not chatFrame.messageTypeList then return end
        local hasWhisper, hasInform = false, false
        for _, t in ipairs(chatFrame.messageTypeList) do
            if t == "WHISPER" then hasWhisper = true end
            if t == "WHISPER_INFORM" then hasInform = true end
        end
        if not hasWhisper then ChatFrame_AddMessageGroup(chatFrame, "WHISPER") end
        if not hasInform then ChatFrame_AddMessageGroup(chatFrame, "WHISPER_INFORM") end
    end

    local function OpenWhisperInput(chatFrame, baseName)
        if not chatFrame or not baseName then return end
        local ticker = CreateFrame("Frame")
        ticker:SetScript("OnUpdate", function(self)
            self:SetScript("OnUpdate", nil)
            ChatFrame_OpenChat("/w " .. baseName .. " ", chatFrame)
        end)
    end

    -- Регистрирует ключ в списке настроек (чтобы вкладка осталась в списке,
    -- даже если её закрыть)
    local function RememberKey(baseName)
        nsDbc4.settings = nsDbc4.settings or {}
        nsDbc4.settings.whisper_tabs = nsDbc4.settings.whisper_tabs or {}
        nsDbc4.settings.whisper_tabs[baseName] = true
    end

    local function RestoreExistingTabs()
        for i = 1, NUM_CHAT_WINDOWS do
            local f = _G["ChatFrame"..i]
            if f and f.name then
                local base = f.name:match("^Шепот: (.+)$")
                if base then
                    EnsureMessageGroups(f)
                    InstallFilters(f, base)
                    RememberKey(base)
                end
            end
        end
    end

    local function MoveToSeparateTab(playerName)
        if not playerName or playerName == "" then return end
        local baseName = GetBaseName(playerName)

        local existing = FindTabByName(baseName)
        if existing then
            EnsureMessageGroups(existing)
            InstallFilters(existing, baseName)
            RememberKey(baseName)
            FCF_DockFrame(existing)
            FCF_SelectDockFrame(existing)
            PlayHistory(existing, baseName)
            OpenWhisperInput(existing, baseName)
            return
        end

        local tabName = "Шепот: " .. baseName
        local chatFrame = FCF_OpenNewWindow(tabName)
        if not chatFrame then return end

        FCF_DockFrame(chatFrame)
        FCF_SelectDockFrame(chatFrame)

        ChatFrame_RemoveAllMessageGroups(chatFrame)
        ChatFrame_AddMessageGroup(chatFrame, "WHISPER")
        ChatFrame_AddMessageGroup(chatFrame, "WHISPER_INFORM")

        InstallFilters(chatFrame, baseName)
        RememberKey(baseName)

        PlayHistory(chatFrame, baseName)
        OpenWhisperInput(chatFrame, baseName)
    end

    hooksecurefunc("FCF_SelectDockFrame", function(frame)
        if frame and frame.name then
            local nameFromTab = frame.name:match("^Шепот: (.+)$")
            if nameFromTab then
                PlayHistory(frame, nameFromTab)
                OpenWhisperInput(frame, nameFromTab)
            end
        end
    end)

    local function AddWhisperTabMenuEntry(name)
        if not name or name == UNKNOWNOBJECT then return end
        UIDropDownMenu_AddButton({
            text = "В отдельную вкладку",
            notCheckable = 1,
            func = function() MoveToSeparateTab(name) end,
        }, 1)
    end

    hooksecurefunc("UnitPopup_ShowMenu", function(dropdownMenu, which, unit, name)
        if which == "CHAT_ROSTER" or which == "FRIEND" then
            AddWhisperTabMenuEntry(name)
        end
    end)
    hooksecurefunc("FriendsFrame_ShowDropdown", function(name)
        AddWhisperTabMenuEntry(name)
    end)

    WT.Tabs = {
        Open = MoveToSeparateTab,
        Find = FindTabByName,

        -- Закрыть вкладку в чате, но оставить ключ в списке настроек
        DeleteFromChat = function(key)
            local f = FindTabByName(key)
            if f then FCF_Close(f) end
        end,

        -- Показать/скрыть вкладку (для чекбокса)
        SetVisible = function(key, visible)
            local f = FindTabByName(key)
            if visible then
                if not f then
                    MoveToSeparateTab(key)
                else
                    FCF_DockFrame(f)
                    FCF_SelectDockFrame(f)
                end
            else
                if f then FCF_Close(f) end
            end
        end,

        -- Удалить вкладку полностью: из чата и из списка настроек
        DeleteFull = function(key)
            local f = FindTabByName(key)
            if f then FCF_Close(f) end
            if nsDbc4.settings and nsDbc4.settings.whisper_tabs then
                nsDbc4.settings.whisper_tabs[key] = nil
            end
            if WT.historyStore then
                WT.historyStore[key] = nil
            end
        end,
    }

    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:SetScript("OnEvent", function(self)
        self:UnregisterAllEvents()
        RestoreExistingTabs()
    end)

end, 4)