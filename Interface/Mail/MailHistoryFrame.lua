-- ============================================================================
-- NSQC4 / Interface / MailHistoryFrame
-- Окно истории отправленных писем. Только UI.
-- ============================================================================

NSQC4 = NSQC4 or {}

NSQC4.RegisterModule("ui_mail", function()

    local M = {}
    NSQC4.MailHistoryFrame = M

    local frame

    -- ========================================================================
    -- Создание окна (однократно)
    -- ========================================================================
    local function Create()
        if frame then return frame end

        local f = CreateFrame("Frame", "NSQC4MailHistoryFrame", UIParent)
        f:SetSize(420, 380)
        f:SetPoint("CENTER")
        f:SetFrameStrata("DIALOG")
        f:SetBackdrop({
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 12,
            insets = { left = 4, right = 4, top = 4, bottom = 4 },
        })
        f:SetBackdropColor(0, 0, 0, 0.9)
        f:SetBackdropBorderColor(0.5, 0.5, 0.5, 1)
        f:Hide()
        f:SetMovable(true)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)

        local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOP", f, "TOP", 0, -10)
        title:SetText("История отправок")

        local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)

        local scroll = CreateFrame("ScrollingMessageFrame", nil, f)
        scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -35)
        scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 10)
        scroll:SetFontObject(GameFontNormal)
        scroll:SetJustifyH("LEFT")
        scroll:SetFading(false)
        scroll:SetMaxLines(3000)
        f.scroll = scroll

        frame = f
        return f
    end

    -- ========================================================================
    -- Рендер одной записи (кратко, построчно)
    -- ========================================================================
    local function RenderEntry(scroll, e)
        -- Строка 1: время | кому | тема
        scroll:AddMessage(string.format(
            "  |cffaaaaaa%s|r |cffffd100%s|r — %s",
            e.time or "??:??",
            e.to or "?",
            (e.subject and e.subject ~= "") and e.subject or "(без темы)"
        ))

        -- Строка 2: текст письма (обрезан до 120 символов)
        if e.body and e.body ~= "" then
            local body = e.body
            if #body > 120 then body = body:sub(1, 120) .. "…" end
            scroll:AddMessage("    |cff808080" .. body .. "|r")
        end

        -- Строка 3+: вложения (по одной, кликабельные)
        if e.attachments and #e.attachments > 0 then
            for _, att in ipairs(e.attachments) do
                local label = att.link or att.name or "?"
                if att.count and att.count > 1 then
                    label = label .. " x" .. att.count
                end
                scroll:AddMessage("    |cff00ff00+ " .. label .. "|r")
            end
        end

        -- Строка: деньги / COD
        if (e.money and e.money > 0) or (e.cod and e.cod > 0) then
            local parts = {}
            if e.money and e.money > 0 then
                table.insert(parts, string.format("%dг", math.floor(e.money / 10000)))
            end
            if e.cod and e.cod > 0 then
                table.insert(parts, string.format("COD %dг", math.floor(e.cod / 10000)))
            end
            scroll:AddMessage("    |cffffd100" .. table.concat(parts, " / ") .. "|r")
        end
    end

    -- ========================================================================
    -- Публичное: обновить и показать
    -- ========================================================================
    function M.Show()
        local f = Create()
        local scroll = f.scroll
        scroll:Clear()

        local groups = NSQC4.MailStorage.GetGroupedByDate()
        if #groups == 0 then
            scroll:AddMessage("|cff808080История пуста.|r")
        else
            for _, g in ipairs(groups) do
                scroll:AddMessage(" ")
                scroll:AddMessage("|cff00ffff" .. g.date .. "|r")
                for _, e in ipairs(g.entries) do
                    RenderEntry(scroll, e)
                end
            end
        end

        f:Show()
    end

    function M.Hide()
        if frame then frame:Hide() end
    end

end, 210)