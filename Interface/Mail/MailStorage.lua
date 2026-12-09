-- ============================================================================
-- NSQC4 / Interface / MailStorage
-- Хранилище истории отправленных писем. Без UI.
-- ============================================================================

NSQC4 = NSQC4 or {}

NSQC4.RegisterModule("ui_mail", function()

    local M = {}
    NSQC4.MailStorage = M

    local MAX_HISTORY = 500

    local function GetHistory()
        nsDbc4.settings.mailHistory = nsDbc4.settings.mailHistory or {}
        return nsDbc4.settings.mailHistory
    end

    -- ========================================================================
    -- Добавление записи
    --   entry = { to, subject, body, attachments, money, cod }
    -- ========================================================================
    function M.Add(entry)
        if not entry or not entry.to or entry.to == "" then return end

        local history = GetHistory()

        local rec = {
            to          = entry.to,
            subject     = entry.subject or "",
            body        = entry.body or "",
            attachments = entry.attachments or {},
            money       = entry.money or 0,
            cod         = entry.cod or 0,
            date        = date("%Y-%m-%d"),
            time        = date("%H:%M"),
        }

        table.insert(history, rec)

        while #history > MAX_HISTORY do
            table.remove(history, 1)
        end

        return rec
    end

    function M.GetAll()
        return GetHistory()
    end

    -- ========================================================================
    -- Группировка по датам, новые сверху.
    -- ========================================================================
    function M.GetGroupedByDate()
        local history = GetHistory()
        local groups = {}
        local byDate = {}

        for i = #history, 1, -1 do
            local e = history[i]
            local d = e.date or "??"
            local g = byDate[d]
            if not g then
                g = { date = d, entries = {} }
                byDate[d] = g
                table.insert(groups, g)
            end
            table.insert(g.entries, e)
        end

        return groups
    end

end, 200)