-- ============================================================================
-- NSQC4 / Interface / WhisperTab / History.lua
-- Хранилище истории шёпотов. Лимит читается из WT.MAX_HISTORY.
-- ============================================================================

NSQC4.RegisterModule("ui_whisper_tab", function()

    local WT = NSQC4.WhisperTab
    if not WT then return end
    WT.History = WT.History or {}
    local H = WT.History
    local MAX_HISTORY = WT.MAX_HISTORY

    local function GetStore()
        return nsDbc4.settings.whisper_history
    end

    function H:GetBaseName(name)
        if not name or name == "" then return "" end
        local base = name:match("^[^-]+") or name
        return strlower(base)
    end

    function H:Add(key, entry)
        local store = GetStore()
        if not store[key] then store[key] = {} end
        table.insert(store[key], entry)
        while #store[key] > MAX_HISTORY do
            table.remove(store[key], 1)
        end
    end

    function H:Get(key)
        return GetStore()[key]
    end

    function H:GetAll()
        return GetStore()
    end

    function H:Remove(key)
        GetStore()[key] = nil
    end

    function H:GetMax()
        return MAX_HISTORY
    end

end, 2)