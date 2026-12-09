-- ============================================================================
-- NSQC4 / Interface / WhisperTab / PlayHistory.lua
-- Отрисовка истории в чат-фрейм.
-- ============================================================================

NSQC4.RegisterModule("ui_whisper_tab", function()

    local WT = NSQC4.WhisperTab
    if not WT then return end
    local historyStore = WT.historyStore
    local FormatTime = WT.FormatTime

    function WT.PlayHistory(chatFrame, playerName)
        if not chatFrame then return end

        local targetName = strlower(playerName)
        local history = nil
        for k, v in pairs(historyStore) do
            if strlower(k) == targetName then
                history = v
                break
            end
        end

        chatFrame:Clear()

        if not history or #history == 0 then
            chatFrame:AddMessage("--- История пуста ---", 0.5, 0.5, 0.5)
            return
        end

        chatFrame:AddMessage("--- История переписки ---", 0.5, 0.5, 0.5)
        for _, entry in ipairs(history) do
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