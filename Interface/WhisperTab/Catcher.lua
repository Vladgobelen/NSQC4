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
    local FormatTime = WT.FormatTime

    local function AppendToOpenTab(key, entry)
        if not (WT.Tabs and WT.Tabs.Find) then return end
        local chatFrame = WT.Tabs.Find(key)
        if not chatFrame then return end

        local timeStr = entry.time and FormatTime(entry.time) or ""
        if entry.isIncoming then
            local link = "|Hplayer:" .. entry.author .. "|h[" .. entry.author .. "]|h"
            chatFrame:AddMessage(timeStr .. link .. " шепчет: " .. entry.msg, 1.0, 0.5, 1.0)
        else
            local link = "|Hplayer:" .. entry.author .. "|h[" .. entry.author .. "]|h"
            chatFrame:AddMessage(timeStr .. "К " .. link .. ": " .. entry.msg, 0.8, 0.5, 1.0)
        end
    end

    local function Store(event, msg, author)
        local key = GetBaseName(author)
        local isIncoming = (event == "CHAT_MSG_WHISPER")

        if key == GetBaseName(UnitName("player")) then
            if isIncoming then return end
        end

        if not historyStore[key] then historyStore[key] = {} end

        local entry = {
            author = author,
            msg = msg,
            isIncoming = isIncoming,
            time = time(),
        }

        table.insert(historyStore[key], entry)

        while #historyStore[key] > MAX_HISTORY do
            table.remove(historyStore[key], 1)
        end

        -- Если вкладка ещё не открыта и включено автооткрытие — открываем её.
        -- PlayHistory внутри Open отрисует историю (включая это сообщение).
        if nsDbc4 and nsDbc4.settings and nsDbc4.settings.whisper_auto_tab then
            if WT.Tabs and WT.Tabs.Find and WT.Tabs.Open then
                if not WT.Tabs.Find(key) then
                    WT.Tabs.Open(author, true)
                    return
                end
            end
        end

        -- Если вкладка уже была открыта ранее — просто дописываем новое сообщение.
        AppendToOpenTab(key, entry)
    end

    local ev = CreateFrame("Frame")
    ev:RegisterEvent("CHAT_MSG_WHISPER")
    ev:RegisterEvent("CHAT_MSG_WHISPER_INFORM")
    ev:SetScript("OnEvent", function(self, event, msg, author, ...)
        Store(event, msg, author)
    end)

end, 2)
