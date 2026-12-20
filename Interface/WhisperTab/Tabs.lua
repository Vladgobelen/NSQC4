-- ============================================================================
-- NSQC4 / Interface / WhisperTab / Tabs.lua
-- Создание вкладок, хук на клик. Пункт меню "В отдельную вкладку" — в Menu.lua.
-- Фильтры и группы вешаются ПРИ ОТКРЫТИИ вкладки, а не при создании.
-- + восстановление для существующих вкладок на PLAYER_ENTERING_WORLD
-- + разворот таблицы, если в Open пришёл не ник, а unit-popup data
-- + ПОДРОБНАЯ ОТЛАДКА (включается /ns_wtdebug)
-- + БЕЗОПАСНОЕ создание вкладки: FCF_OpenNewWindow с ником кириллицей
--   в 3.3.5a может вернуть nil — тогда создаём безымянную и ставим name вручную.
-- + НЕ переиспользуем слот с чужим name (иначе затираем чужую вкладку)
-- + Фильтрация шёпотов из общих вкладок при включённой настройке whisper_auto_tab
-- ============================================================================

NSQC4.RegisterModule("ui_whisper_tab", function()

    local WT = NSQC4.WhisperTab
    if not WT then return end
    local GetBaseName = WT.GetBaseName
    local MakeTabName = WT.MakeTabName
    local ParseTabName = WT.ParseTabName
    local PlayHistory = WT.PlayHistory

    local function NormalizeTabName(s)
        if not s then return "" end
        s = strlower(s)
        s = s:gsub("^%s+", ""):gsub("%s+$", "")
        return s
    end

    -- Свободен ли слот: name пустой / nil / UNKNOWNOBJECT
    local function IsFrameFree(f)
        if not f then return false end
        local n = f.name
        return (n == nil or n == "" or n == UNKNOWNOBJECT)
    end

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
            if GetBaseName(author) == baseName then return false end
            return true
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

    local function OnTabOpened(chatFrame, baseName, silent)
        if not chatFrame or not baseName then return end
        AttachGroups(chatFrame)
        AttachFilters(chatFrame, baseName)
        RememberKey(baseName)
        PlayHistory(chatFrame, baseName)
        if not silent then
            OpenWhisperInput(chatFrame, baseName)
        end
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

    -- Скрываем шёпоты в основных вкладках, если включена галочка "Личка в новой вкладке"
    local function GlobalWhisperFilter(self, event, msg, author, ...)
        if not (nsDbc4 and nsDbc4.settings and nsDbc4.settings.whisper_auto_tab) then
            return false
        end
        local authorBase = GetBaseName(author)
        if authorBase == "" then return false end

        local tabBase = self.name and ParseTabName(self.name)
        if tabBase and GetBaseName(tabBase) == authorBase then
            return false -- это вкладка данного игрока, пропускаем
        end
        return true -- блокируем во всех остальных вкладках (Общий, Бой и т.д.)
    end

    ChatFrame_AddMessageEventFilter("CHAT_MSG_WHISPER", GlobalWhisperFilter)
    ChatFrame_AddMessageEventFilter("CHAT_MSG_WHISPER_INFORM", GlobalWhisperFilter)

    local function DumpTabs(tag)
        WT.Log("--- DumpTabs [%s] ---", tag)
        WT.Log("NUM_CHAT_WINDOWS = %s", tostring(NUM_CHAT_WINDOWS))
        for i = 1, NUM_CHAT_WINDOWS do
            local f = _G["ChatFrame"..i]
            if f then
                local nm = f.name
                WT.Log("  CF%d: name=[%s] len=%s norm=[%s] free=%s",
                    i,
                    tostring(nm),
                    nm and #nm or -1,
                    tostring(NormalizeTabName(nm)),
                    tostring(IsFrameFree(f))
                )
            else
                WT.Log("  CF%d: <nil>", i)
            end
        end
        WT.Log("--- end DumpTabs ---")
    end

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

    -- Находит самый старший ChatFrameN (по индексу), начиная с fromIndex
    local function FindNewestTabAfter(fromIndex)
        for i = NUM_CHAT_WINDOWS, fromIndex, -1 do
            local f = _G["ChatFrame"..i]
            if f then return f end
        end
        return nil
    end

    -- Создаёт вкладку. Ключевое отличие: НЕ переименовываем чужой занятый слот.
    local function CreateTabSafe(tabName)
        local wantNorm = NormalizeTabName(tabName)

        -- Шаг 1: обычный путь
        WT.Log("CreateTabSafe: попытка FCF_OpenNewWindow([%s])", tabName)
        local ok, result = pcall(FCF_OpenNewWindow, tabName)
        WT.Log("CreateTabSafe: ok=%s result=%s name=[%s]",
            tostring(ok), tostring(result), tostring(result and result.name))

        if ok and result then
            local resNorm = NormalizeTabName(result.name)
            -- Слот либо свободен, либо уже наш (совпадает имя) — можно брать.
            if IsFrameFree(result) or resNorm == wantNorm then
                result.name = tabName
                local tab = _G[result:GetName().."Tab"]
                if tab and tab.SetText then tab:SetText(tabName) end
                return result
            end
            -- Слот занят ЧУЖИМ именем — не трогаем, идём дальше.
            WT.Log("CreateTabSafe: слот %s занят чужим name=[%s], пропускаем",
                tostring(result:GetName()), tostring(result.name))
        end

        -- Шаг 2: fallback-поиск по f.name (вдруг клиент создал с нормализованным именем)
        for i = 1, NUM_CHAT_WINDOWS do
            local f = _G["ChatFrame"..i]
            if f and f.name and NormalizeTabName(f.name) == wantNorm then
                WT.Log("CreateTabSafe: fallback нашёл CF%d", i)
                return f
            end
        end

        -- Шаг 3: создаём безымянную, ставим name вручную.
        -- ВАЖНО: после FCF_OpenNewWindow() без аргумента клиент может вернуть
        -- уже занятый слот — тогда ищем следующий СВОБОДНЫЙ.
        WT.Log("CreateTabSafe: пробуем FCF_OpenNewWindow() без аргумента")
        local ok2, result2 = pcall(FCF_OpenNewWindow)
        WT.Log("CreateTabSafe: FCF_OpenNewWindow() ok=%s result=%s name=[%s]",
            tostring(ok2), tostring(result2), tostring(result2 and result2.name))

        local newFrame = nil
        if ok2 and result2 and IsFrameFree(result2) then
            newFrame = result2
        end

        if not newFrame then
            -- Ищем любой свободный слот
            for i = 1, NUM_CHAT_WINDOWS do
                local f = _G["ChatFrame"..i]
                if f and IsFrameFree(f) then
                    newFrame = f
                    WT.Log("CreateTabSafe: найден свободный слот CF%d", i)
                    break
                end
            end
        end

        if newFrame then
            local oldName = newFrame.name
            newFrame.name = tabName
            local tab = _G[newFrame:GetName().."Tab"]
            if tab and tab.SetText then tab:SetText(tabName) end
            WT.Log("CreateTabSafe: присвоили name [%s] -> [%s] (было [%s])",
                tostring(oldName), tabName, tostring(oldName))
            return newFrame
        end

        WT.Log("CreateTabSafe: ВСЁ ПРОВАЛИЛОСЬ, вкладка не создана")
        return nil
    end

    local function MoveToSeparateTab(playerName, silent)
        WT.Log("======== MoveToSeparateTab START ========")
        WT.Log("raw playerName = [%s] type=%s", tostring(playerName), type(playerName))

        playerName = ResolveName(playerName)
        if not playerName or playerName == "" then
            WT.Log("ABORT: не удалось получить строку-ник")
            return nil
        end

        local baseName = GetBaseName(playerName)
        WT.Log("baseName = [%s]", tostring(baseName))

        if baseName == "" then
            WT.Log("ABORT: baseName пустой")
            return nil
        end

        local tabName = MakeTabName(baseName)
        WT.Log("tabName = [%s] len=%s", tabName, tostring(#tabName))

        local existing = FindTabByName(baseName)
        WT.Log("FindTabByName(%s) -> %s", baseName, tostring(existing and existing.name))

        if existing then
            WT.Log("Ветка EXISTING: докаем и открываем")
            FCF_DockFrame(existing)
            if not silent then
                FCF_SelectDockFrame(existing)
            end
            OnTabOpened(existing, baseName, silent)
            WT.Log("======== MoveToSeparateTab END (existing) ========")
            return existing
        end

        local chatFrame = CreateTabSafe(tabName)

        if not chatFrame then
            WT.Log("ИТОГ: НЕ УДАЛОСЬ создать вкладку [%s]", tabName)
            DumpTabs("final failure")
            return nil
        end

        WT.Log("Создана/найдена вкладка: %s (name=[%s])",
            tostring(chatFrame:GetName()), tostring(chatFrame.name))

        FCF_DockFrame(chatFrame)
        if not silent then
            FCF_SelectDockFrame(chatFrame)
        end

        ChatFrame_RemoveAllMessageGroups(chatFrame)
        ChatFrame_AddMessageGroup(chatFrame, "WHISPER")
        ChatFrame_AddMessageGroup(chatFrame, "WHISPER_INFORM")

        OnTabOpened(chatFrame, baseName, silent)
        WT.Log("======== MoveToSeparateTab END (created) ========")
        return chatFrame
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

    SLASH_NS_WTDUMP1 = "/ns_wtdump"
    SlashCmdList["NS_WTDUMP"] = function()
        local old = WT.DEBUG
        WT.DEBUG = true
        DumpTabs("manual /ns_wtdump")
        WT.DEBUG = old
    end

    WT.Log("Tabs.lua loaded, Open=%s", tostring(MoveToSeparateTab))

end, 4)
