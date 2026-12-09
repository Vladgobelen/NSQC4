-- ============================================================================
-- NSQC4 / Interface / WhisperTab / PlayHistory.lua
-- Отрисовка истории в чат-фрейм.
-- В чат грузятся ТОЛЬКО последние N записей (CHAT_HISTORY_LIMIT).
-- Полная история доступна отдельно через окно настроек (HistoryView).
-- ============================================================================

NSQC4.RegisterModule("ui_whisper_tab", function()

    local WT = NSQC4.WhisperTab
    if not WT then return end
    local historyStore = WT.historyStore
    local GetBaseName = WT.GetBaseName
    local FormatTime = WT.FormatTime

    -- Сколько последних записей выводить в чат при открытии вкладки.
    -- Вся история целиком доступна через HistoryView (кнопка "Показать историю").
    local CHAT_HISTORY_LIMIT = 50

    function WT.PlayHistory(chatFrame, playerName)
        if not chatFrame then return end

        local targetName = GetBaseName(playerName)
        local history = historyStore[targetName]

        chatFrame:Clear()

        if not history or #history == 0 then
            chatFrame:AddMessage("--- История пуста ---", 0.5, 0.5, 0.5)
            return
        end

        local total = #history
        local startIdx = total - CHAT_HISTORY_LIMIT + 1
        if startIdx < 1 then startIdx = 1 end

        if total > CHAT_HISTORY_LIMIT then
            chatFrame:AddMessage(
                "--- История переписки (последние " .. CHAT_HISTORY_LIMIT ..
                " из " .. total .. ", полная — в настройках) ---",
                0.5, 0.5, 0.5)
        else
            chatFrame:AddMessage("--- История переписки ---", 0.5, 0.5, 0.5)
        end

        for i = startIdx, total do
            local entry = history[i]
            local timeStr = entry.time and FormatTime(entry.time) or ""
            if entry.isIncoming then
                local playerLink = "|Hplayer:" .. entry.author .. "|h[" .. entry.author .. "]|h"
                chatFrame:AddMessage(timeStr .. playerLink .. " шепчет: " .. entry.msg, 1.0, 0.5, 1.0)
            else
                local playerLink = "|Hplayer:" .. playerName .. "|h[" .. playerName .. "]|h"
                chatFrame:AddMessage(timeStr .. "К " .. playerLink .. ": " .. entry.msg, 0.8, 0.5, 1.0)
            end
        end
        chatFrame:AddMessage("--- Конец истории ---", 0.5, 0.5, 0.5)
    end

end, 3)