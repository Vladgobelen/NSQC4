-- ============================================================================
-- NSQC4 / Interface / WhisperTab / Catcher.lua
-- ПЕРЕХВАТ + ПОЛНАЯ ОТЛАДКА
-- ============================================================================

NSQC4.RegisterModule("ui_whisper_tab", function()

    local WT = NSQC4.WhisperTab
    if not WT then
        DEFAULT_CHAT_FRAME:AddMessage("|cffff0000[WT-DBG]|r Catcher: WT == nil, модуль не загружен")
        return
    end
    local historyStore = WT.historyStore
    local MAX_HISTORY = WT.MAX_HISTORY
    local GetBaseName = WT.GetBaseName
    local Log = WT.Log

    local isProcessingWhisper = false
    local timeLeft = 0

    local function CatchWhisper(self, event, msg, author, ...)
        -- Логируем ВСЕГДА, даже если DEBUG выключен — иначе не увидим
        DEFAULT_CHAT_FRAME:AddMessage(string.format(
            "|cff00ffff[WT-CATCH]|r event=%s self='%s' author='%s' base='%s' msg='%s' busy=%s",
            tostring(event), tostring(self and self.name), tostring(author),
            tostring(GetBaseName and GetBaseName(author)), tostring(msg),
            tostring(isProcessingWhisper)))

        if isProcessingWhisper then
            DEFAULT_CHAT_FRAME:AddMessage("|cff00ffff[WT-CATCH]|r   → ПРОПУСК: isProcessingWhisper == true")
            return false
        end
        isProcessingWhisper = true
        timeLeft = 0

        local key = GetBaseName(author)
        if not historyStore[key] then historyStore[key] = {} end

        table.insert(historyStore[key], {
            author = author,
            msg = msg,
            isIncoming = (event == "CHAT_MSG_WHISPER")
        })

        while #historyStore[key] > MAX_HISTORY do
            table.remove(historyStore[key], 1)
        end

        DEFAULT_CHAT_FRAME:AddMessage(string.format(
            "|cff00ffff[WT-CATCH]|r   → ЗАПИСАНО key='%s' total=%d",
            key, #historyStore[key]))

        return false
    end

    for i = 1, NUM_CHAT_WINDOWS do
        local f = _G["ChatFrame"..i]
        if f then
            ChatFrame_AddMessageEventFilter("CHAT_MSG_WHISPER", CatchWhisper)
            ChatFrame_AddMessageEventFilter("CHAT_MSG_WHISPER_INFORM", CatchWhisper)
            DEFAULT_CHAT_FRAME:AddMessage("|cff00ffff[WT-CATCH]|r фильтр повешен на ChatFrame"..i)
        end
    end

    local resetFrame = CreateFrame("Frame")
    resetFrame:SetScript("OnUpdate", function(self, elapsed)
        if isProcessingWhisper then
            timeLeft = timeLeft + elapsed
            if timeLeft > 0.1 then
                isProcessingWhisper = false
                timeLeft = 0
            end
        end
    end)

    DEFAULT_CHAT_FRAME:AddMessage("|cff00ffff[WT-CATCH]|r модуль Catcher загружен")

end, 2)