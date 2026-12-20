-- ============================================================================
-- NSQC4 / Interface / WhisperTab / WhisperTab.lua
-- Namespace, настройки. Грузится ПЕРВЫМ.
-- ============================================================================

NSQC4.RegisterModule("ui_whisper_tab", function()

    nsDbc4.settings = nsDbc4.settings or {}
    nsDbc4.settings.whisper_history = nsDbc4.settings.whisper_history or {}
    nsDbc4.settings.whisper_tabs = nsDbc4.settings.whisper_tabs or {}
    if nsDbc4.settings.whisper_auto_tab == nil then
        nsDbc4.settings.whisper_auto_tab = false
    end

    -- Настройки отображения времени в истории
    nsDbc4.settings.whisper_time = nsDbc4.settings.whisper_time or {}
    local T = nsDbc4.settings.whisper_time
    if T.showDay    == nil then T.showDay    = true end
    if T.showHour   == nil then T.showHour   = true end
    if T.showMinute == nil then T.showMinute = true end
    if T.showSecond == nil then T.showSecond = true end

    NSQC4.WhisperTab = NSQC4.WhisperTab or {}
    local WT = NSQC4.WhisperTab
    WT.historyStore = nsDbc4.settings.whisper_history
    WT.MAX_HISTORY = 2000
    WT.DEBUG = false

    -- Суффикс-маркер имени вкладки для парсинга. Формат имени: "Ник нсщ".
    WT.TAB_SUFFIX = " нсщ"

    function WT.Log(fmt, ...)
        if not WT.DEBUG then return end
        local msg = select("#", ...) > 0 and string.format(fmt, ...) or fmt
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ffff[WT-DBG]|r " .. tostring(msg))
    end

    function WT.GetBaseName(name)
        if type(name) ~= "string" or name == "" then return "" end
        local base = name:match("^[^-]+") or name
        return strlower(base)
    end

    -- Имя вкладки для ника: "ник нсщ"
    function WT.MakeTabName(baseName)
        return baseName .. WT.TAB_SUFFIX
    end

    -- Парсинг имени вкладки: "ник нсщ" → "ник". Иначе nil.
    function WT.ParseTabName(fullName)
        if type(fullName) ~= "string" then return nil end
        return fullName:match("^(.+)" .. WT.TAB_SUFFIX .. "$")
    end

    -- Возвращает строку времени по Unix time с учётом настроек.
    -- Если все компоненты выключены — возвращает пустую строку.
    function WT.FormatTime(ts)
        if not ts then return "" end
        local T = nsDbc4.settings.whisper_time
        local d = date("*t", ts)
        if not d then return "" end

        local parts = {}
        if T.showDay    then table.insert(parts, string.format("%02d", d.day))  end
        if T.showHour   then table.insert(parts, string.format("%02d", d.hour)) end
        if T.showMinute then table.insert(parts, string.format("%02d", d.min))  end
        if T.showSecond then table.insert(parts, string.format("%02d", d.sec))  end

        if #parts == 0 then return "" end
        return "[" .. table.concat(parts, ":") .. "] "
    end

    SLASH_NS_WTDEBUG1 = "/ns_wtdebug"
    SlashCmdList["NS_WTDEBUG"] = function()
        WT.DEBUG = not WT.DEBUG
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ffff[WT-DBG]|r " ..
            (WT.DEBUG and "|cff00ff00ВКЛ|r" or "|cffff0000ВЫКЛ|r"))
    end

end, 1)

NSQC4.SetModuleMeta("ui_whisper_tab", {
    label   = "Вкладка шепота",
    tooltip = "ПКМ по нику → вкладка с историей. Кнопка «W» → настройки.",
    order   = 240,
})
