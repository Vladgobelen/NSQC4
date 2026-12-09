-- ============================================================================
-- NSQC4 / Interface / WhisperTab / HistoryView.lua
-- Окно истории (виртуальная прокрутка). Открывается из окна настроек.
-- Без регистрации кнопки "W" и команды /ns_whisper.
-- ============================================================================

NSQC4.RegisterModule("ui_whisper_tab", function()

    local WT = NSQC4.WhisperTab
    if not WT then
        DEFAULT_CHAT_FRAME:AddMessage("|cffff0000[WT-HIST]|r HistoryView: WT == nil, выходим")
        return
    end

    local historyStore = WT.historyStore
    local GetBaseName = WT.GetBaseName

    local VIEWPORT_ROWS = 50
    local ROW_HEIGHT = 16

    local frame, scrollFrame, contentFrame
    local rows = {}
    local currentPlayer
    local currentOffset = 0
    local currentHistory = {}

    local function CreateRow(parent, index)
        local row = CreateFrame("Frame", nil, parent)
        row:SetHeight(ROW_HEIGHT)
        row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
        row:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, -(index - 1) * ROW_HEIGHT)
        row.text = row:CreateFontString(nil, "OVERLAY", "ChatFontNormal")
        row.text:SetPoint("LEFT", row, "LEFT", 4, 0)
        row.text:SetPoint("RIGHT", row, "RIGHT", -4, 0)
        row.text:SetJustifyH("LEFT")
        return row
    end

    local function RenderRows()
        local total = #currentHistory
        local startIdx = total - VIEWPORT_ROWS - currentOffset + 1
        if startIdx < 1 then startIdx = 1 end

        for i = 1, VIEWPORT_ROWS do
            local row = rows[i]
            local idx = startIdx + i - 1
            local entry = currentHistory[idx]
            if entry then
                if entry.isIncoming then
                    local link = "|Hplayer:" .. entry.author .. "|h[" .. entry.author .. "]|h"
                    row.text:SetText(link .. " шепчет: " .. entry.msg)
                    row.text:SetTextColor(1.0, 0.5, 1.0)
                else
                    local link = "|Hplayer:" .. currentPlayer .. "|h[" .. currentPlayer .. "]|h"
                    row.text:SetText("К " .. link .. ": " .. entry.msg)
                    row.text:SetTextColor(0.8, 0.5, 1.0)
                end
                row:Show()
            else
                row:Hide()
            end
        end
    end

    local function UpdateContentHeight()
        local total = #currentHistory
        local visible = math.min(total, VIEWPORT_ROWS)
        local h = math.max(VIEWPORT_ROWS * ROW_HEIGHT, visible * ROW_HEIGHT)
        if contentFrame then
            contentFrame:SetSize(contentFrame:GetWidth() or 1, h)
        end
    end

    local function CreateFrame_()
        if frame then return end

        frame = CreateFrame("Frame", "NSQC4_WhisperHistory", UIParent)
        frame:SetSize(620, VIEWPORT_ROWS * ROW_HEIGHT + 80)
        frame:SetPoint("CENTER")
        frame:SetBackdrop({
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 16,
            insets = { left = 4, right = 4, top = 4, bottom = 4 }
        })
        frame:SetBackdropColor(0, 0, 0, 0.9)
        frame:SetMovable(true)
        frame:EnableMouse(true)
        frame:RegisterForDrag("LeftButton")
        frame:SetScript("OnDragStart", frame.StartMoving)
        frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
        frame:Hide()

        frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        frame.title:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -10)
        frame.title:SetText("История")

        local closeBtn = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
        closeBtn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -2)
        closeBtn:SetScript("OnClick", function() frame:Hide() end)

        scrollFrame = CreateFrame("ScrollFrame", "NSQC4_WhisperHistoryScroll", frame, "UIPanelScrollFrameTemplate")
        scrollFrame:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -35)
        scrollFrame:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -30, 40)

        contentFrame = CreateFrame("Frame", "NSQC4_WhisperHistoryContent", scrollFrame)
        contentFrame:SetSize(1, VIEWPORT_ROWS * ROW_HEIGHT)
        scrollFrame:SetScrollChild(contentFrame)

        for i = 1, VIEWPORT_ROWS do
            rows[i] = CreateRow(contentFrame, i)
        end

        scrollFrame:SetScript("OnSizeChanged", function(self, w, h)
            if contentFrame and w and w > 1 then
                contentFrame:SetWidth(w)
            end
        end)

        local moreBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        moreBtn:SetSize(140, 22)
        moreBtn:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 10, 10)
        moreBtn:SetText("Загрузить выше")
        moreBtn:SetScript("OnClick", function()
            currentOffset = currentOffset + VIEWPORT_ROWS
            local maxOffset = math.max(0, #currentHistory - VIEWPORT_ROWS)
            if currentOffset > maxOffset then currentOffset = maxOffset end
            RenderRows()
            UpdateContentHeight()
            scrollFrame:SetVerticalScroll(0)
        end)

        local lessBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        lessBtn:SetSize(140, 22)
        lessBtn:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 160, 10)
        lessBtn:SetText("Вниз")
        lessBtn:SetScript("OnClick", function()
            currentOffset = currentOffset - VIEWPORT_ROWS
            if currentOffset < 0 then currentOffset = 0 end
            RenderRows()
            UpdateContentHeight()
            scrollFrame:SetVerticalScroll(0)
        end)
    end

    function WT.ShowHistory(playerName)
        CreateFrame_()
        currentPlayer = GetBaseName(playerName)
        currentOffset = 0
        currentHistory = historyStore[currentPlayer] or {}

        frame.title:SetText("История: " .. currentPlayer .. " (" .. #currentHistory .. ")")
        RenderRows()
        UpdateContentHeight()
        scrollFrame:SetVerticalScroll(0)
        frame:Show()
    end

    -- Публичный API, чтобы Settings мог вызвать WT.HistoryView:Show(...)
    WT.HistoryView = {
        Show = function(self, key) WT.ShowHistory(key) end,
        Hide = function(self) if frame then frame:Hide() end end,
    }

end, 6)