-- ============================================================================
-- NSQC4 / Interface / WhisperTab / WhisperTab.lua
-- Namespace, настройки. Грузится ПЕРВЫМ.
-- ============================================================================

NSQC4.RegisterModule("ui_whisper_tab", function()

    nsDbc4.settings = nsDbc4.settings or {}
    nsDbc4.settings.whisper_history = nsDbc4.settings.whisper_history or {}
    nsDbc4.settings.whisper_tabs = nsDbc4.settings.whisper_tabs or {}

    NSQC4.WhisperTab = NSQC4.WhisperTab or {}
    local WT = NSQC4.WhisperTab
    WT.historyStore = nsDbc4.settings.whisper_history
    WT.MAX_HISTORY = 2000
    -- Суффикс-маркер имени вкладки для парсинга. Формат имени: "Ник нсщ".
    WT.TAB_SUFFIX = " нсщ"
    WT.DEBUG = false

    function WT.Log(fmt, ...)
        if not WT.DEBUG then return end
        local msg = select("#", ...) > 0 and string.format(fmt, ...) or fmt
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ffff[WT-DBG]|r " .. tostring(msg))
    end

    function WT.GetBaseName(name)
        if not name or name == "" then return "" end
        local base = name:match("^[^-]+") or name
        return strlower(base)
    end

    -- Имя вкладки для ника: "ник нсщ"
    function WT.MakeTabName(baseName)
        return baseName .. WT.TAB_SUFFIX
    end

    -- Парсинг имени вкладки: "ник нсщ" → "ник". Иначе nil.
    function WT.ParseTabName(fullName)
        if not fullName then return nil end
        local base = fullName:match("^(.+)" .. WT.TAB_SUFFIX .. "$")
        return base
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