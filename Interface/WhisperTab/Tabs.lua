-- ============================================================================
-- NSQC4 / Interface / WhisperTab / Tabs.lua
-- Создание вкладок, хук на клик. Меню ПКМ по нику — в Menu.lua (единый источник).
-- Имя вкладки: "ник нсщ". Парсинг строго по суффиксу " нсщ".
-- ============================================================================

NSQC4.RegisterModule("ui_whisper_tab", function()

    local WT = NSQC4.WhisperTab
    if not WT then return end
    local GetBaseName = WT.GetBaseName
    local PlayHistory = WT.PlayHistory
    local MakeTabName = WT.MakeTabName
    local ParseTabName = WT.ParseTabName

    local function FindTabByName(playerName)
        local tabName = MakeTabName(GetBaseName(playerName))
        for i = 1, NUM_CHAT_WINDOWS do
            local f = _G["ChatFrame"..i]
            if f and f.name and f.name:lower() == tabName:lower() then
                return f
            end
        end
        return nil
    end

    local function AttachFilters(chatFrame, baseName)
        if chatFrame._nsqc4FilterInstalled then return end
        chatFrame._nsqc4FilterInstalled = true

        local selfName = GetBaseName(UnitName("player"))
        local isSelfTab = (baseName == selfName)

        ChatFrame_AddMessageEventFilter("CHAT_MSG_WHISPER", function(self, event, msg, author, ...)
            if self ~= chatFrame then return false end
            if isSelfTab then return true end
            if GetBaseName(author) == baseName then return false end
            return true
        end)
        ChatFrame_AddMessageEventFilter("CHAT_MSG_WHISPER_INFORM", function(self, event, msg, author, ...)
            if self ~= chatFrame then return false end
            return false
        end)
    end

    local function AttachGroups(chatFrame)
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

    local function RememberKey(baseName)
        nsDbc4.settings = nsDbc4.settings or {}
        nsDbc4.settings.whisper_tabs = nsDbc4.settings.whisper_tabs or {}
        nsDbc4.settings.whisper_tabs[baseName] = true
    end

    local function OnTabOpened(chatFrame, baseName)
        if not chatFrame or not baseName then return end
        AttachGroups(chatFrame)
        AttachFilters(chatFrame, baseName)
        RememberKey(baseName)
        PlayHistory(chatFrame, baseName)
        OpenWhisperInput(chatFrame, baseName)
    end

    local function RestoreExistingTabs()
        for i = 1, NUM_CHAT_WINDOWS do
            local f = _G["ChatFrame"..i]
            if f and f.name then
                local base = ParseTabName(f.name)
                if base then
                    AttachGroups(f)
                    AttachFilters(f, base)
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
            FCF_DockFrame(existing)
            FCF_SelectDockFrame(existing)
            OnTabOpened(existing, baseName)
            return
        end

        local tabName = MakeTabName(baseName)
        local chatFrame = FCF_OpenNewWindow(tabName)
        if not chatFrame then return end

        FCF_DockFrame(chatFrame)
        FCF_SelectDockFrame(chatFrame)

        ChatFrame_RemoveAllMessageGroups(chatFrame)
        ChatFrame_AddMessageGroup(chatFrame, "WHISPER")
        ChatFrame_AddMessageGroup(chatFrame, "WHISPER_INFORM")

        OnTabOpened(chatFrame, baseName)
    end

    hooksecurefunc("FCF_SelectDockFrame", function(frame)
        if frame and frame.name then
            local base = ParseTabName(frame.name)
            if base then
                OnTabOpened(frame, base)
            end
        end
    end)

    -- Меню ПКМ по нику НЕ трогаем здесь. Единственный источник — Menu.lua.

    WT.Tabs = {
        Open = MoveToSeparateTab,
        Find = FindTabByName,

        SetVisible = function(key, visible)
            local f = FindTabByName(key)
            if visible then
                if not f then
                    MoveToSeparateTab(key)
                else
                    FCF_DockFrame(f)
                    FCF_SelectDockFrame(f)
                    OnTabOpened(f, key)
                end
            else
                if f then FCF_Close(f) end
            end
        end,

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