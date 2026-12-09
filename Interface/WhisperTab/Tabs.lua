-- ============================================================================
-- NSQC4 / Interface / WhisperTab / Tabs.lua
-- Создание вкладок, хук на клик. Пункт меню "В отдельную вкладку" — в Menu.lua.
-- Фильтры и группы вешаются ПРИ ОТКРЫТИИ вкладки, а не при создании.
-- + восстановление для существующих вкладок на PLAYER_ENTERING_WORLD
-- + разворот таблицы, если в Open пришёл не ник, а unit-popup data
-- + ПОДРОБНАЯ ОТЛАДКА (включается /ns_wtdebug)
-- ============================================================================

NSQC4.RegisterModule("ui_whisper_tab", function()

    local WT = NSQC4.WhisperTab
    if not WT then return end
    local GetBaseName = WT.GetBaseName
    local MakeTabName = WT.MakeTabName
    local ParseTabName = WT.ParseTabName
    local PlayHistory = WT.PlayHistory

    -- Максимально мягкое сравнение: lower + убрать ВСЕ пробелы/табы по краям
    local function NormalizeTabName(s)
        if not s then return "" end
        s = strlower(s)
        s = s:gsub("^%s+", ""):gsub("%s+$", "")
        return s
    end

    -- Прямой скан по f.name. Сравниваем и с MakeTabName(base),
    -- и с «голым» base — на случай, если вкладка создана без суффикса.
    local function FindTabByName(playerName)
        local base = GetBaseName(playerName)
        if base == "" then return nil end
        local wantFull = NormalizeTabName(MakeTabName(base))
        local wantBase = NormalizeTabName(base)

        for i = 1, NUM_CHAT_WINDOWS do
            local f = _G["ChatFrame"..i]
            if f and f.name then
                local n = NormalizeTabName(f.name)
                if n == wantFull or n == wantBase then
                    return f
                end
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

    -- Главная функция: вызывается при открытии любой вкладки "ник нсщ"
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
                    base = GetBaseName(base)
                    AttachGroups(f)
                    AttachFilters(f, base)
                    RememberKey(base)
                end
            end
        end
    end

    -- Подробный дамп всех вкладок чата
    local function DumpTabs(tag)
        WT.Log("--- DumpTabs [%s] ---", tag)
        WT.Log("NUM_CHAT_WINDOWS = %s", tostring(NUM_CHAT_WINDOWS))
        for i = 1, NUM_CHAT_WINDOWS do
            local f = _G["ChatFrame"..i]
            if f then
                local nm = f.name
                WT.Log("  CF%d: name=[%s] len=%s norm=[%s]",
                    i,
                    tostring(nm),
                    nm and #nm or -1,
                    tostring(NormalizeTabName(nm))
                )
            else
                WT.Log("  CF%d: <nil>", i)
            end
        end
        WT.Log("--- end DumpTabs ---")
    end

    -- Пытается достать строку-ник из того, что пришло в Open.
    -- В 3.3.5a из некоторых меню приходит unit-popup data (таблица).
    local function ResolveName(v)
        if type(v) == "string" then return v end
        if type(v) ~= "table" then return nil end

        WT.Log("ResolveName: пришла таблица, дамп ключей:")
        for k, val in pairs(v) do
            WT.Log("   [%s] = %s (%s)", tostring(k), tostring(val), type(val))
        end

        local candidates = {
            v.name, v.fullName, v.unitName, v.playerName,
            v[1], v.text,
        }
        for _, c in ipairs(candidates) do
            if type(c) == "string" and c ~= "" then
                WT.Log("ResolveName: выбрано поле = [%s]", c)
                return c
            end
        end
        WT.Log("ResolveName: строкового поля не найдено")
        return nil
    end

    local function MoveToSeparateTab(playerName)
        WT.Log("======== MoveToSeparateTab START ========")
        WT.Log("raw playerName = [%s] type=%s", tostring(playerName), type(playerName))

        playerName = ResolveName(playerName)
        if not playerName or playerName == "" then
            WT.Log("ABORT: не удалось получить строку-ник")
            return
        end

        local baseName = GetBaseName(playerName)
        WT.Log("baseName = [%s]", tostring(baseName))

        if baseName == "" then
            WT.Log("ABORT: baseName пустой")
            return
        end

        local tabName = MakeTabName(baseName)
        WT.Log("tabName = [%s] len=%s", tabName, tostring(#tabName))

        -- 1) Ищем существующую вкладку
        local existing = FindTabByName(baseName)
        WT.Log("FindTabByName(%s) -> %s", baseName, tostring(existing and existing.name))

        if existing then
            WT.Log("Ветка EXISTING: докаем и открываем")
            FCF_DockFrame(existing)
            FCF_SelectDockFrame(existing)
            OnTabOpened(existing, baseName)
            WT.Log("======== MoveToSeparateTab END (existing) ========")
            return
        end

        -- 2) Пробуем создать
        WT.Log("Вызов FCF_OpenNewWindow([%s]) ...", tabName)
        local ok, chatFrame = pcall(FCF_OpenNewWindow, tabName)
        WT.Log("FCF_OpenNewWindow: ok=%s result=%s", tostring(ok), tostring(chatFrame))

        if not ok then
            WT.Log("FCF_OpenNewWindow ВЫБРОСИЛ ОШИБКУ. Скорее всего имя вкладки невалидно.")
            DumpTabs("after error")
            return
        end

        -- 3) Fallback: FCF_OpenNewWindow вернул nil, но вкладка уже есть —
        --    клиент мог нормализовать имя. Ищем ещё раз, ещё мягче.
        if not chatFrame then
            WT.Log("FCF_OpenNewWindow вернул nil. Пробуем fallback-поиск по f.name...")
            local want = NormalizeTabName(tabName)
            for i = 1, NUM_CHAT_WINDOWS do
                local f = _G["ChatFrame"..i]
                if f and f.name then
                    local n = NormalizeTabName(f.name)
                    WT.Log("  fallback CF%d: norm=[%s] vs want=[%s] match=%s",
                        i, n, want, tostring(n == want))
                    if n == want then
                        chatFrame = f
                        WT.Log("  fallback НАШЁЛ вкладку CF%d", i)
                        break
                    end
                end
            end
        end

        if not chatFrame then
            WT.Log("ИТОГ: НЕ УДАЛОСЬ создать или найти вкладку [%s]", tabName)
            WT.Log("Причина: FCF_OpenNewWindow вернул nil и fallback-поиск не нашёл совпадений.")
            WT.Log("Возможные причины:")
            WT.Log("  - имя вкладки [%s] содержит недопустимые символы (кириллица/пробел) для этой сборки", tabName)
            WT.Log("  - достигнут лимит NUM_CHAT_WINDOWS (%s)", tostring(NUM_CHAT_WINDOWS))
            WT.Log("  - имя уже занято, но f.name отличается невидимыми символами")
            DumpTabs("final failure")
            return
        end

        WT.Log("Создана/найдена вкладка: %s", tostring(chatFrame.name))

        FCF_DockFrame(chatFrame)
        FCF_SelectDockFrame(chatFrame)

        ChatFrame_RemoveAllMessageGroups(chatFrame)
        ChatFrame_AddMessageGroup(chatFrame, "WHISPER")
        ChatFrame_AddMessageGroup(chatFrame, "WHISPER_INFORM")

        OnTabOpened(chatFrame, baseName)
        WT.Log("======== MoveToSeparateTab END (created) ========")
    end

    hooksecurefunc("FCF_SelectDockFrame", function(frame)
        if frame and frame.name then
            local base = ParseTabName(frame.name)
            if base then
                OnTabOpened(frame, GetBaseName(base))
            end
        end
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
                    OnTabOpened(f, GetBaseName(key))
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

    -- Ручной дамп по команде: /ns_wtdump
    SLASH_NS_WTDUMP1 = "/ns_wtdump"
    SlashCmdList["NS_WTDUMP"] = function()
        local old = WT.DEBUG
        WT.DEBUG = true
        DumpTabs("manual /ns_wtdump")
        WT.DEBUG = old
    end

    WT.Log("Tabs.lua loaded, Open=%s", tostring(MoveToSeparateTab))

end, 4)