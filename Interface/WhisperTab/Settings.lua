-- ============================================================================
-- NSQC4 / Interface / WhisperTab / Settings.lua
-- Окно настроек вкладок. Имя вкладки: "ник нсщ". Парсинг по суффиксу.
-- ============================================================================

NSQC4.RegisterModule("ui_whisper_tab", function()

    local WT = NSQC4.WhisperTab
    if not WT then return end
    local MakeTabName = WT.MakeTabName
    local ParseTabName = WT.ParseTabName

    WT.Settings = WT.Settings or {}
    local S = WT.Settings

    local function EnsureStore()
        nsDbc4.settings = nsDbc4.settings or {}
        nsDbc4.settings.whisper_tabs = nsDbc4.settings.whisper_tabs or {}
        return nsDbc4.settings.whisper_tabs
    end

    local mainFrame
    local detailFrame
    local listContent
    local listScroll
    local listRows = {}
    local currentKey

    local ROW_HEIGHT = 24

    local function FindChatFrame(key)
        local tabName = MakeTabName(key)
        for i = 1, NUM_CHAT_WINDOWS do
            local f = _G["ChatFrame"..i]
            if f and f.name and f.name:lower() == tabName:lower() then
                return f
            end
        end
        return nil
    end

    local function CollectKeys()
        local store = EnsureStore()
        local seen = {}
        local keys = {}

        for k in pairs(store) do
            if not seen[k] then
                seen[k] = true
                table.insert(keys, k)
            end
        end

        for i = 1, NUM_CHAT_WINDOWS do
            local f = _G["ChatFrame"..i]
            if f and f.name then
                local base = ParseTabName(f.name)
                if base and not seen[base] then
                    seen[base] = true
                    table.insert(keys, base)
                    store[base] = true
                end
            end
        end

        table.sort(keys)
        return keys
    end

    local function CreateListRow(parent, index)
        local row = CreateFrame("Button", nil, parent)
        row:SetHeight(ROW_HEIGHT)
        row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
        row:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, -(index - 1) * ROW_HEIGHT)
        row:EnableMouse(true)

        row.text = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.text:SetPoint("LEFT", row, "LEFT", 6, 0)
        row.text:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        row.text:SetJustifyH("LEFT")
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")

        row:SetScript("OnClick", function(self)
            if self.key then
                WT.Settings:ShowDetail(self.key)
            end
        end)
        return row
    end

    local function BuildList()
        if not listContent then return end
        for _, row in ipairs(listRows) do row:Hide() end

        local keys = CollectKeys()
        local contentHeight = math.max(1, #keys * ROW_HEIGHT)

        local scrollWidth = listScroll:GetWidth()
        if not scrollWidth or scrollWidth <= 1 then scrollWidth = 1 end
        listContent:SetSize(scrollWidth, contentHeight)

        for i, key in ipairs(keys) do
            local row = listRows[i]
            if not row then
                row = CreateListRow(listContent, i)
                listRows[i] = row
            end
            row.key = key
            local present = FindChatFrame(key) ~= nil
            local mark = present and "|cff00ff00[в чате]|r" or "|cffff0000[закрыта]|r"
            row.text:SetText(mark .. "  " .. MakeTabName(key))
            row:Show()
        end
    end

    local function CreateMainFrame()
        if mainFrame then return end

        mainFrame = CreateFrame("Frame", "NSQC4_WhisperSettings", UIParent)
        mainFrame:SetSize(340, 420)
        mainFrame:SetPoint("CENTER")
        mainFrame:SetBackdrop({
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 16,
            insets = { left = 4, right = 4, top = 4, bottom = 4 }
        })
        mainFrame:SetBackdropColor(0, 0, 0, 0.9)
        mainFrame:SetMovable(true)
        mainFrame:EnableMouse(true)
        mainFrame:RegisterForDrag("LeftButton")
        mainFrame:SetScript("OnDragStart", mainFrame.StartMoving)
        mainFrame:SetScript("OnDragStop", mainFrame.StopMovingOrSizing)
        mainFrame:Hide()

        mainFrame.title = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        mainFrame.title:SetPoint("TOPLEFT", mainFrame, "TOPLEFT", 10, -10)
        mainFrame.title:SetText("Вкладки шёпота")

        local closeBtn = CreateFrame("Button", nil, mainFrame, "UIPanelCloseButton")
        closeBtn:SetPoint("TOPRIGHT", mainFrame, "TOPRIGHT", -2, -2)
        closeBtn:SetScript("OnClick", function() mainFrame:Hide() end)

        local autoTabCB = CreateFrame("CheckButton", "NSQC4_WhisperAutoTabCB", mainFrame, "UICheckButtonTemplate")
        autoTabCB:SetPoint("TOPLEFT", mainFrame, "TOPLEFT", 10, -32)
        autoTabCB.text = autoTabCB:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        autoTabCB.text:SetPoint("LEFT", autoTabCB, "RIGHT", 4, 0)
        autoTabCB.text:SetText("Личка в новой вкладке")
        autoTabCB:SetChecked(nsDbc4.settings.whisper_auto_tab)
        autoTabCB:SetScript("OnClick", function(self)
            nsDbc4.settings.whisper_auto_tab = self:GetChecked() and true or false
        end)

        listScroll = CreateFrame("ScrollFrame", "NSQC4_WhisperSettingsScroll", mainFrame, "UIPanelScrollFrameTemplate")
        listScroll:SetPoint("TOPLEFT", mainFrame, "TOPLEFT", 10, -65)
        listScroll:SetPoint("BOTTOMRIGHT", mainFrame, "BOTTOMRIGHT", -30, 10)

        listContent = CreateFrame("Frame", "NSQC4_WhisperSettingsContent", listScroll)
        listContent:SetSize(1, 1)
        listScroll:SetScrollChild(listContent)

        listScroll:SetScript("OnSizeChanged", function(self, w, h)
            if listContent and w and w > 1 then
                listContent:SetWidth(w)
            end
        end)
    end

    local function CreateDetailFrame()
        if detailFrame then return end

        detailFrame = CreateFrame("Frame", "NSQC4_WhisperSettingsDetail", UIParent)
        detailFrame:SetSize(360, 380)
        detailFrame:SetPoint("CENTER", 220, 0)
        detailFrame:SetBackdrop({
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 16,
            insets = { left = 4, right = 4, top = 4, bottom = 4 }
        })
        detailFrame:SetBackdropColor(0, 0, 0, 0.9)
        detailFrame:SetMovable(true)
        detailFrame:EnableMouse(true)
        detailFrame:RegisterForDrag("LeftButton")
        detailFrame:SetScript("OnDragStart", detailFrame.StartMoving)
        detailFrame:SetScript("OnDragStop", detailFrame.StopMovingOrSizing)
        detailFrame:Hide()

        detailFrame.title = detailFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        detailFrame.title:SetPoint("TOPLEFT", detailFrame, "TOPLEFT", 10, -10)
        detailFrame.title:SetText("Вкладка")

        local closeBtn = CreateFrame("Button", nil, detailFrame, "UIPanelCloseButton")
        closeBtn:SetPoint("TOPRIGHT", detailFrame, "TOPRIGHT", -2, -2)
        closeBtn:SetScript("OnClick", function() detailFrame:Hide() end)

        local cb = CreateFrame("CheckButton", "NSQC4_WhisperDetailCB", detailFrame, "UICheckButtonTemplate")
        cb:SetPoint("TOPLEFT", detailFrame, "TOPLEFT", 15, -40)
        cb.text = cb:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        cb.text:SetPoint("LEFT", cb, "RIGHT", 4, 0)
        cb.text:SetText("Отображать вкладку")
        cb:SetScript("OnClick", function(self)
            if not currentKey then return end
            if self:GetChecked() then
                local frame = FindChatFrame(currentKey)
                if not frame then
                    if WT.Tabs and WT.Tabs.Open then
                        WT.Tabs.Open(currentKey)
                    end
                else
                    FCF_DockFrame(frame)
                    FCF_SelectDockFrame(frame)
                end
            else
                local frame = FindChatFrame(currentKey)
                if frame then
                    FCF_Close(frame)
                end
            end
            BuildList()
        end)
        detailFrame.cb = cb

        local showHistory = CreateFrame("Button", nil, detailFrame, "UIPanelButtonTemplate")
        showHistory:SetSize(320, 24)
        showHistory:SetPoint("TOPLEFT", detailFrame, "TOPLEFT", 15, -80)
        showHistory:SetText("Показать историю")
        showHistory:SetScript("OnClick", function()
            if currentKey and WT.ShowHistory then
                WT.ShowHistory(currentKey)
            end
        end)

        local delTab = CreateFrame("Button", nil, detailFrame, "UIPanelButtonTemplate")
        delTab:SetSize(320, 24)
        delTab:SetPoint("TOPLEFT", detailFrame, "TOPLEFT", 15, -115)
        delTab:SetText("Удалить вкладку")
        delTab:SetScript("OnClick", function()
            if not currentKey then return end
            if WT.Tabs and WT.Tabs.DeleteFull then
                WT.Tabs.DeleteFull(currentKey)
            else
                local frame = FindChatFrame(currentKey)
                if frame then FCF_Close(frame) end
                local store = EnsureStore()
                store[currentKey] = nil
                if WT.historyStore then WT.historyStore[currentKey] = nil end
            end
            detailFrame:Hide()
            BuildList()
        end)

        -- Секция "Время в истории"
        local timeHeader = detailFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        timeHeader:SetPoint("TOPLEFT", detailFrame, "TOPLEFT", 15, -155)
        timeHeader:SetText("Время в истории:")

        -- Превью обновляется при любом клике по чекбоксам времени
        detailFrame.preview = detailFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        detailFrame.preview:SetPoint("TOPLEFT", detailFrame, "TOPLEFT", 15, -290)
        detailFrame.preview:SetTextColor(0.7, 0.7, 0.7)

        local function UpdatePreview()
            local sample = WT.FormatTime(time())
            detailFrame.preview:SetText("Пример: " .. (sample ~= "" and sample or "(время скрыто)"))
        end
        detailFrame.UpdatePreview = UpdatePreview

        local function MakeTimeCheck(label, settingKey, yOffset)
            local check = CreateFrame("CheckButton", nil, detailFrame, "UICheckButtonTemplate")
            check:SetPoint("TOPLEFT", detailFrame, "TOPLEFT", 25, yOffset)
            check.text = check:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            check.text:SetPoint("LEFT", check, "RIGHT", 4, 0)
            check.text:SetText(label)
            check:SetChecked(nsDbc4.settings.whisper_time[settingKey])
            check:SetScript("OnClick", function(self)
                nsDbc4.settings.whisper_time[settingKey] = self:GetChecked() and true or false
                UpdatePreview()
            end)
            return check
        end

        MakeTimeCheck("День",    "showDay",    -180)
        MakeTimeCheck("Часы",    "showHour",   -205)
        MakeTimeCheck("Минуты",  "showMinute", -230)
        MakeTimeCheck("Секунды", "showSecond", -255)
    end

    function S:Toggle()
        CreateMainFrame()
        CreateDetailFrame()
        if mainFrame:IsShown() then
            mainFrame:Hide()
        else
            mainFrame:Show()
            BuildList()
        end
    end

    function S:ShowDetail(key)
        if not key then return end
        CreateDetailFrame()
        currentKey = key

        local frame = FindChatFrame(key)
        detailFrame.title:SetText("Вкладка: " .. MakeTabName(key))
        detailFrame.cb:SetChecked(frame ~= nil and true or false)
        if detailFrame.UpdatePreview then detailFrame.UpdatePreview() end
        detailFrame:Show()
    end

    if NSQC4.SlashPanel_RegisterButton then
        NSQC4.SlashPanel_RegisterButton("W", "/ns_whisper", "Вкладки шёпота", function()
            WT.Settings:Toggle()
        end)
    end

    SLASH_NS_WHISPER1 = "/ns_whisper"
    SlashCmdList["NS_WHISPER"] = function()
        WT.Settings:Toggle()
    end

end, 6)
