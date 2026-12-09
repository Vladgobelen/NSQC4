-- ============================================================================
-- NSQC4 / Interface / WhisperTab / Tabs.lua
-- Создание вкладок, хук на клик, меню ПКМ по нику.
-- Фильтры и группы вешаются ПРИ ОТКРЫТИИ вкладки, а не при создании.
-- + восстановление для существующих вкладок на PLAYER_ENTERING_WORLD
-- ============================================================================

NSQC4.RegisterModule("ui_whisper_tab", function()

    local WT = NSQC4.WhisperTab
    if not WT then return end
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

    -- Навешивает фильтры на вкладку. Вызывается при КАЖДОМ открытии,
    -- но реально вешает только один раз (флаг _nsqc4FilterInstalled).
    local function AttachFilters(chatFrame, baseName)
        if chatFrame._nsqc4FilterInstalled then return end
        chatFrame._nsqc4FilterInstalled = true

        local selfName = GetBaseName(UnitName("player"))
        local isSelfTab = (baseName == selfName)

        ChatFrame_AddMessageEventFilter("CHAT_MSG_WHISPER", function(self, event, msg, author, ...)
            if self ~= chatFrame then return false end
            -- Вкладка на самого себя: входящие не показываем
            if isSelfTab then return true end
            if GetBaseName(author) == baseName then return false end
            return true
        end)
        ChatFrame_AddMessageEventFilter("CHAT_MSG_WHISPER_INFORM", function(self, event, msg, author, ...)
            if self ~= chatFrame then return false end
            -- Исходящие показываем всегда (в т.ч. на вкладке-на-себя)
            return false
        end)
    end

    -- Включает группы WHISPER/WHISPER_INFORM, если их нет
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

    -- Главная функция: вызывается при открытии любой вкладки "Шепот: X"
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
                local base = f.name:match("^Шепот: (.+)$")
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

        local tabName = "Шепот: " .. baseName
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
            local nameFromTab = frame.name:match("^Шепот: (.+)$")
            if nameFromTab then
                OnTabOpened(frame, nameFromTab)
            end
        end
    end)

    -- Защита от дублей: пункт добавляется только если его ещё нет в меню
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

    -- Запоминаем "текущего" юнита, для которого строится меню,
    -- чтобы не добавлять пункт для чужих ников.
    local currentMenuName = nil

    hooksecurefunc("UnitPopup_ShowMenu", function(dropdownMenu, which, unit, name)
        if which == "CHAT_ROSTER" or which == "FRIEND" then
            currentMenuName = name
        else
            currentMenuName = nil
        end
    end)

    hooksecurefunc("UnitPopup_ShowMenu", function(dropdownMenu, which, unit, name)
        if which ~= "CHAT_ROSTER" and which ~= "FRIEND" then return end
        if not name or name == UNKNOWNOBJECT then return end
        if AlreadyAdded() then return end
        UIDropDownMenu_AddButton({
            text = "В отдельную вкладку",
            notCheckable = 1,
            func = function() MoveToSeparateTab(name) end,
        }, 1)
    end)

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