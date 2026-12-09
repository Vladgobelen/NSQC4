-- ============================================================================
-- NSQC4 / Interface / WhisperTab / PlayHistory.lua
-- Отрисовка истории в чат-фрейм.
-- ============================================================================

NSQC4.RegisterModule("ui_whisper_tab", function()

    local WT = NSQC4.WhisperTab
    if not WT then return end
    local historyStore = WT.historyStore
    local Log = WT.Log

    function WT.PlayHistory(chatFrame, playerName)
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ffff[WT-PLAY]|r PlayHistory frame='"..
            tostring(chatFrame and chatFrame.name).."' player='"..tostring(playerName).."'")
        if not chatFrame then
            DEFAULT_CHAT_FRAME:AddMessage("|cffff0000[WT-PLAY]|r   chatFrame == nil")
            return
        end

        local targetName = strlower(playerName)
        local history = nil
        for k, v in pairs(historyStore) do
            if strlower(k) == targetName then
                history = v
                break
            end
        end

        DEFAULT_CHAT_FRAME:AddMessage("|cff00ffff[WT-PLAY]|r   entries="..tostring(history and #history or "nil"))

        chatFrame:Clear()
        if not history or #history == 0 then
            chatFrame:AddMessage("--- История пуста ---", 0.5, 0.5, 0.5)
            DEFAULT_CHAT_FRAME:AddMessage("|cff00ffff[WT-PLAY]|r   → пусто")
            return
        end

        chatFrame:AddMessage("--- История переписки ---", 0.5, 0.5, 0.5)
        for _, entry in ipairs(history) do
            if entry.isIncoming then
                local playerLink = "|Hplayer:" .. entry.author .. "|h[" .. entry.author .. "]|h"
                chatFrame:AddMessage(playerLink .. " шепчет: " .. entry.msg, 1.0, 0.5, 1.0)
            else
                local playerLink = "|Hplayer:" .. playerName .. "|h[" .. playerName .. "]|h"
                chatFrame:AddMessage("К " .. playerLink .. ": " .. entry.msg, 0.8, 0.5, 1.0)
            end
        end
        chatFrame:AddMessage("--- Конец истории ---", 0.5, 0.5, 0.5)
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ffff[WT-PLAY]|r   → отрисовано "..#history.." записей")
    end

end, 3)