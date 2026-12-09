-- ============================================================================
-- NSQC4 / Interface / WhisperTab / Catcher.lua
-- Перехват шёпотов. Только запись в историю. Без AddMessage, без фильтров.
-- Слушаем событие один раз (не на каждом фрейме) — дублей нет.
-- ============================================================================

NSQC4.RegisterModule("ui_whisper_tab", function()

    local WT = NSQC4.WhisperTab
    if not WT then return end
    local historyStore = WT.historyStore
    local MAX_HISTORY = WT.MAX_HISTORY
    local GetBaseName = WT.GetBaseName

    local function Store(event, msg, author)
        local key = GetBaseName(author)
        local isIncoming = (event == "CHAT_MSG_WHISPER")

        -- Переписка с самим собой: сохраняем только исходящие.
        if key == GetBaseName(UnitName("player")) then
            if isIncoming then return end
        end

        if not historyStore[key] then historyStore[key] = {} end

        table.insert(historyStore[key], {
            author = author,
            msg = msg,
            isIncoming = isIncoming,
            time = time(), -- Unix time
        })

        while #historyStore[key] > MAX_HISTORY do
            table.remove(historyStore[key], 1)
        end
    end

    local ev = CreateFrame("Frame")
    ev:RegisterEvent("CHAT_MSG_WHISPER")
    ev:RegisterEvent("CHAT_MSG_WHISPER_INFORM")
    ev:SetScript("OnEvent", function(self, event, msg, author, ...)
        Store(event, msg, author)
    end)

end, 2)