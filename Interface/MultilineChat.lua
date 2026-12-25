-- ============================================================================
-- NSQC4 / Interface / MultilineChat
-- Кнопка "*" у строки ввода чата (ChatFrame1EditBox .. ChatFrameNEditBox).
-- Хранилище: nsDbc4.multiline_chat
-- Возможности:
--   - Shift + Enter → перенос строки
--   - Enter         → отправка всех строк в активный канал с задержкой 0.1 с
--   - Авторазбиение строк длиннее 254 байт с учётом UTF-8 (кириллица)
--   - Переключение каналов по командам (/г, /о, /п, /р, /w Ник, /1 и др.)
--   - История последних 100 сообщений с сохранением между сессиями
-- ============================================================================

NSQC4.RegisterModule("multiline_chat", function()

    local SEND_DELAY = 0.1
    local MAX_BYTES = 254
    local MAX_HISTORY = 100

    local hookedBoxes = {}
    local activeSourceBox = nil
    local isSwitchingToMultiline = false
    local multiFrame = nil
    local settingsFrame = nil

    local historyOffset = 0
    local draftText = ""

    local currentChannel = {
        chatType = "SAY",
        language = nil,
        target   = nil,
    }

    -- ========================================================================
    -- Работа с хранилищем nsDbc4.multiline_chat
    -- ========================================================================
    local function EnsureStorage()
        nsDbc4 = nsDbc4 or {}
        nsDbc4.multiline_chat = nsDbc4.multiline_chat or {}
        local s = nsDbc4.multiline_chat
        if type(s.enabled) ~= "boolean" then
            s.enabled = false
        end
        if type(s.history) ~= "table" then
            s.history = {}
        end
        return s
    end

    local function IsMultilineEnabled()
        return EnsureStorage().enabled
    end

    local function SetMultilineEnabled(val)
        EnsureStorage().enabled = val and true or false
    end

    -- ========================================================================
    -- Работа с историей
    -- ========================================================================
    local function SaveHistoryLine(eb, text)
        if not text or text == "" then return end

        local hist = EnsureStorage().history
        if hist[#hist] ~= text then
            table.insert(hist, text)
            while #hist > MAX_HISTORY do
                table.remove(hist, 1)
            end
        end

        if eb then
            eb:AddHistoryLine(text)
        end
        if activeSourceBox then
            activeSourceBox:AddHistoryLine(text)
        end
    end

    local function RestoreHistoryToEditBox(eb)
        if not eb then return end
        local hist = EnsureStorage().history
        eb:SetHistoryLines(MAX_HISTORY)
        for _, line in ipairs(hist) do
            eb:AddHistoryLine(line)
        end
    end

    -- ========================================================================
    -- Разбиение строки на части <= 254 байт без разрыва UTF-8 символов
    -- ========================================================================
    local function SplitByUtf8Bytes(str, maxBytes)
        if not str or str == "" then return {} end
        if #str <= maxBytes then
            return { str }
        end

        local parts = {}
        local pos = 1
        local len = #str

        while pos <= len do
            local endPos = pos + maxBytes - 1
            if endPos >= len then
                table.insert(parts, str:sub(pos, len))
                break
            end

            local cut = endPos
            while cut >= pos do
                local b = str:byte(cut + 1)
                if not b or b < 128 or b >= 192 then
                    break
                end
                cut = cut - 1
            end

            if cut < pos then
                cut = endPos
            end

            local slice = str:sub(pos, cut)
            local lastSpace = slice:match("^.*()%s+")
            if lastSpace and lastSpace > (#slice - 40) and lastSpace > 1 then
                cut = pos + lastSpace - 1
            end

            local chunk = str:sub(pos, cut):match("^%s*(.-)%s*$")
            if chunk and chunk ~= "" then
                table.insert(parts, chunk)
            end

            pos = cut + 1
            while pos <= len and str:sub(pos, pos) == " " do
                pos = pos + 1
            end
        end

        return parts
    end

    -- ========================================================================
    -- Таблица слэш-команд для переключения каналов (EN + RU)
    -- ========================================================================
    local CHANNEL_ALIASES = {
        ["/s"] = "SAY",           ["/с"] = "SAY",           ["/say"] = "SAY",           ["/сказать"] = "SAY",
        ["/y"] = "YELL",          ["/к"] = "YELL",          ["/yell"] = "YELL",         ["/крик"] = "YELL",
        ["/g"] = "GUILD",         ["/г"] = "GUILD",         ["/guild"] = "GUILD",       ["/гильдия"] = "GUILD",
        ["/o"] = "OFFICER",       ["/о"] = "OFFICER",       ["/officer"] = "OFFICER",   ["/офицер"] = "OFFICER",
        ["/p"] = "PARTY",         ["/п"] = "PARTY",         ["/party"] = "PARTY",       ["/группа"] = "PARTY",
        ["/ra"] = "RAID",         ["/р"] = "RAID",          ["/raid"] = "RAID",         ["/рейд"] = "RAID",
        ["/rw"] = "RAID_WARNING", ["/ор"] = "RAID_WARNING",
        ["/bg"] = "BATTLEGROUND", ["/пб"] = "BATTLEGROUND",
    }

    local function FormatChannelPrefix(chatType, target)
        if chatType == "GUILD" then return "[Гильдия]: " end
        if chatType == "OFFICER" then return "[Офицеры]: " end
        if chatType == "PARTY" then return "[Группа]: " end
        if chatType == "RAID" then return "[Рейд]: " end
        if chatType == "RAID_WARNING" then return "[Объявление рейду]: " end
        if chatType == "BATTLEGROUND" then return "[Поле боя]: " end
        if chatType == "YELL" then return "[Крик]: " end
        if chatType == "WHISPER" or chatType == "BN_WHISPER" then
            return "[Шёпот " .. tostring(target or "") .. "]: "
        end
        if chatType == "CHANNEL" then
            local _, name = GetChannelName(target or 0)
            return "[" .. tostring(target or "") .. (name and (". " .. name) or "") .. "]: "
        end
        return "[Сказать]: "
    end

    local function UpdateMultilineHeader()
        if not multiFrame then return end
        multiFrame.header:SetText(
            FormatChannelPrefix(currentChannel.chatType, currentChannel.target)
            .. "|cff888888(Shift+Enter — перенос, Enter — отправить, Вверх/Вниз — история)|r"
        )
    end

    local function TryParseChannelPrefix(text)
        if not text or text:sub(1, 1) ~= "/" then
            return false, text
        end

        local wCmd, wTarget, wRest = text:match("^(/%S+)%s+(%S+)%s+(.*)$")
        if wCmd then
            local low = wCmd:lower()
            if low == "/w" or low == "/ш" or low == "/whisper" or low == "/tell" or low == "/t" or low == "/шёпот" or low == "/шепот" then
                currentChannel.chatType = "WHISPER"
                currentChannel.target   = wTarget
                if activeSourceBox then
                    activeSourceBox:SetAttribute("chatType", "WHISPER")
                    activeSourceBox:SetAttribute("tellTarget", wTarget)
                end
                return true, wRest
            end
        end

        local chNum, chRest = text:match("^/(%d+)%s+(.*)$")
        if chNum then
            local num = tonumber(chNum)
            if num and num >= 1 and num <= 10 then
                currentChannel.chatType = "CHANNEL"
                currentChannel.target   = num
                if activeSourceBox then
                    activeSourceBox:SetAttribute("chatType", "CHANNEL")
                    activeSourceBox:SetAttribute("channelTarget", num)
                end
                return true, chRest
            end
        end

        local cmd, rest = text:match("^(/%S+)%s+(.*)$")
        if cmd then
            local mapped = CHANNEL_ALIASES[cmd:lower()]
            if mapped then
                currentChannel.chatType = mapped
                currentChannel.target   = nil
                if activeSourceBox then
                    activeSourceBox:SetAttribute("chatType", mapped)
                end
                return true, rest
            end
        end

        return false, text
    end

    -- ========================================================================
    -- Очередь отправки сообщений
    -- ========================================================================
    local sendQueue = {}
    local queueFrame = CreateFrame("Frame")
    queueFrame:Hide()

    local function ExecuteSlashOrChat(item)
        local text = item.text
        if not text or text == "" then return end

        if text:sub(1, 1) == "/" and activeSourceBox and type(ChatEdit_ParseText) == "function" then
            activeSourceBox:SetText(text)
            ChatEdit_ParseText(activeSourceBox, 0)
            activeSourceBox:SetText("")
            return
        end

        if item.chatType == "WHISPER" or item.chatType == "BN_WHISPER" then
            if item.target and item.target ~= "" then
                SendChatMessage(text, item.chatType, item.language, item.target)
            end
        elseif item.chatType == "CHANNEL" then
            if item.target then
                SendChatMessage(text, "CHANNEL", item.language, item.target)
            end
        else
            SendChatMessage(text, item.chatType or "SAY", item.language)
        end
    end

    local function FlushOneMessage()
        local item = table.remove(sendQueue, 1)
        if not item then
            queueFrame:Hide()
            return
        end

        ExecuteSlashOrChat(item)

        if #sendQueue == 0 then
            queueFrame:Hide()
        end
    end

    local elapsedTotal = 0
    queueFrame:SetScript("OnUpdate", function(self, elapsed)
        elapsedTotal = elapsedTotal + elapsed
        if elapsedTotal >= SEND_DELAY then
            elapsedTotal = 0
            FlushOneMessage()
        end
    end)

    local function EnqueueLines(rawText, chatType, language, target)
        local clean = rawText:gsub("\r", "")
        local count = 0

        for line in string.gmatch(clean .. "\n", "(.-)\n") do
            local trimmed = line:match("^%s*(.-)%s*$")
            if trimmed and trimmed ~= "" then
                if trimmed:sub(1, 1) == "/" then
                    table.insert(sendQueue, {
                        text     = trimmed,
                        chatType = chatType,
                        language = language,
                        target   = target,
                    })
                    count = count + 1
                else
                    local chunks = SplitByUtf8Bytes(trimmed, MAX_BYTES)
                    for _, chunk in ipairs(chunks) do
                        table.insert(sendQueue, {
                            text     = chunk,
                            chatType = chatType,
                            language = language,
                            target   = target,
                        })
                        count = count + 1
                    end
                end
            end
        end

        if count > 0 then
            elapsedTotal = 0
            FlushOneMessage()
            if #sendQueue > 0 then
                queueFrame:Show()
            end
        end
    end

    -- ========================================================================
    -- Вычисление точной ширины исходного EditBox
    -- ========================================================================
    local function GetExactBoxWidth(srcBox)
        if not srcBox then return 380 end

        local left, right = srcBox:GetLeft(), srcBox:GetRight()
        if left and right and (right - left) > 50 then
            return right - left
        end

        local w = srcBox:GetWidth()
        if w and w > 50 then
            return w
        end

        local parent = srcBox:GetParent()
        if parent and parent:GetWidth() and parent:GetWidth() > 50 then
            return parent:GetWidth()
        end

        return 380
    end

    -- ========================================================================
    -- Кнопка "*" сбоку от EditBox
    -- ========================================================================
    local starBtn = CreateFrame("Button", "NSQC4_ChatStarButton", UIParent)
    starBtn:SetSize(22, 22)
    starBtn:SetFrameStrata("DIALOG")
    starBtn:Hide()

    starBtn:SetBackdrop({
        bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 10,
        insets = { left = 2, right = 2, top = 2, bottom = 2 }
    })
    starBtn:SetBackdropColor(0.1, 0.1, 0.1, 0.9)
    starBtn:SetBackdropBorderColor(0.5, 0.5, 0.5, 0.9)

    local starText = starBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    starText:SetPoint("CENTER", 0, -2)
    starText:SetText("*")

    local function UpdateStarVisual()
        if IsMultilineEnabled() then
            starText:SetTextColor(0.2, 1.0, 0.2)
            starBtn:SetBackdropBorderColor(0.2, 0.8, 0.2, 1)
        else
            starText:SetTextColor(1.0, 0.82, 0.0)
            starBtn:SetBackdropBorderColor(0.5, 0.5, 0.5, 0.9)
        end
    end

    local function AttachStarTo(targetFrame)
        if not targetFrame or not targetFrame:IsShown() then
            starBtn:Hide()
            return
        end
        starBtn:ClearAllPoints()
        starBtn:SetPoint("LEFT", targetFrame, "RIGHT", 2, 0)
        starBtn:SetFrameLevel(targetFrame:GetFrameLevel() + 5)
        UpdateStarVisual()
        starBtn:Show()
    end

    -- ========================================================================
    -- Окно настроек
    -- ========================================================================
    local ApplyModeToActiveChat

    local function ToggleSettingsWindow()
        if not settingsFrame then
            local f = CreateFrame("Frame", "NSQC4_MultilineSettings", UIParent)
            f:SetSize(220, 95)
            f:SetPoint("CENTER")
            f:SetFrameStrata("FULLSCREEN_DIALOG")
            f:EnableMouse(true)
            f:SetMovable(true)
            f:RegisterForDrag("LeftButton")
            f:SetScript("OnDragStart", f.StartMoving)
            f:SetScript("OnDragStop", f.StopMovingOrSizing)

            f:SetBackdrop({
                bgFile   = "Interface\\DialogFrame\\UI-DialogBox-Background",
                edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
                tile = true, tileSize = 32, edgeSize = 16,
                insets = { left = 4, right = 4, top = 4, bottom = 4 }
            })

            local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            title:SetPoint("TOP", 0, -12)
            title:SetText("Настройки строки чата")

            local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
            close:SetPoint("TOPRIGHT", -2, -2)
            close:SetSize(24, 24)

            local cb = CreateFrame("CheckButton", "NSQC4_MultilineCheck", f, "UICheckButtonTemplate")
            cb:SetPoint("TOPLEFT", 18, -38)
            cb:SetSize(24, 24)
            _G[cb:GetName() .. "Text"]:SetText("Мультилайн")

            cb:SetScript("OnShow", function(self)
                self:SetChecked(IsMultilineEnabled())
            end)

            cb:SetScript("OnClick", function(self)
                SetMultilineEnabled(self:GetChecked())
                UpdateStarVisual()
                if ApplyModeToActiveChat then
                    ApplyModeToActiveChat()
                end
            end)

            settingsFrame = f
        end

        if settingsFrame:IsShown() then
            settingsFrame:Hide()
        else
            settingsFrame:ClearAllPoints()
            settingsFrame:SetPoint("BOTTOM", starBtn, "TOP", 0, 6)
            settingsFrame:Show()
        end
    end

    starBtn:SetScript("OnClick", ToggleSettingsWindow)

    -- ========================================================================
    -- Сохранение канала и закрытие
    -- ========================================================================
    local function SaveChannelInfo(srcBox)
        local chatType = srcBox:GetAttribute("chatType") or "SAY"
        local language = srcBox.language or GetDefaultLanguage("player")
        local target = nil

        if chatType == "WHISPER" or chatType == "BN_WHISPER" then
            target = srcBox:GetAttribute("tellTarget")
        elseif chatType == "CHANNEL" then
            target = srcBox:GetAttribute("channelTarget")
        end

        currentChannel.chatType = chatType
        currentChannel.language = language
        currentChannel.target   = target
    end

    local function CloseMultilineBox()
        if multiFrame then
            multiFrame.editBox:ClearFocus()
            multiFrame:Hide()
        end
        if activeSourceBox then
            activeSourceBox:SetText("")
            activeSourceBox:Hide()
            activeSourceBox = nil
        end
        starBtn:Hide()
    end

    local function SubmitMultiline(eb)
        local raw = eb:GetText() or ""

        local changed, stripped = TryParseChannelPrefix(raw)
        if changed then
            raw = stripped
        end

        local trimmedFull = raw:match("^%s*(.-)%s*$")
        if trimmedFull and trimmedFull ~= "" then
            SaveHistoryLine(eb, trimmedFull)
            EnqueueLines(trimmedFull, currentChannel.chatType, currentChannel.language, currentChannel.target)
        end

        historyOffset = 0
        draftText = ""

        eb.ignoreChange = true
        eb:SetText("")
        eb.prevText = ""
        eb.ignoreChange = false

        CloseMultilineBox()
    end

    -- ========================================================================
    -- Многострочный контейнер
    -- ========================================================================
    local function EnsureMultilineFrame()
        if multiFrame then return multiFrame end

        local container = CreateFrame("Frame", "NSQC4_MultilineContainer", UIParent)
        container:SetFrameStrata("DIALOG")
        container:SetHeight(64)
        container:EnableKeyboard(true)
        container:Hide()

        container:SetBackdrop({
            bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 }
        })
        container:SetBackdropColor(0.05, 0.05, 0.08, 0.92)
        container:SetBackdropBorderColor(0.3, 0.7, 1.0, 0.9)

        local header = container:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        header:SetPoint("TOPLEFT", 8, -5)
        header:SetTextColor(0.6, 0.85, 1.0)
        container.header = header

        local scroll = CreateFrame("ScrollFrame", "NSQC4_MultilineScroll", container, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 8, -20)
        scroll:SetPoint("BOTTOMRIGHT", -26, 6)

        local eb = CreateFrame("EditBox", "NSQC4_MultilineEditBox", scroll)
        eb:SetMultiLine(true)
        eb:SetAutoFocus(false)
        eb:SetHistoryLines(MAX_HISTORY)
        eb:SetAltArrowKeyMode(true)
        eb:SetFontObject(ChatFontNormal)
        eb:SetWidth(300)
        eb:SetMaxLetters(4000)
        scroll:SetScrollChild(eb)
        container.editBox = eb

        RestoreHistoryToEditBox(eb)

        eb.prevText = ""
        eb.ignoreChange = false

        local function ResizeToText(text)
            scroll:UpdateScrollChildRect()
            local _, lines = string.gsub(text, "\n", "\n")
            lines = lines + 1
            local newHeight = math.min(180, math.max(64, 28 + lines * 15))
            container:SetHeight(newHeight)
        end

        local function StepHistory(direction)
            local hist = EnsureStorage().history
            local total = #hist
            if total == 0 then return end

            if historyOffset == 0 and direction > 0 then
                draftText = eb:GetText() or ""
            end

            local newOffset = historyOffset + direction
            if newOffset < 0 then newOffset = 0 end
            if newOffset > total then newOffset = total end
            if newOffset == historyOffset then return end

            historyOffset = newOffset
            local picked = (historyOffset == 0) and draftText or hist[total - historyOffset + 1]

            eb.ignoreChange = true
            eb:SetText(picked or "")
            eb.prevText = picked or ""
            eb:SetCursorPosition(#(picked or ""))
            eb.ignoreChange = false

            ResizeToText(picked or "")
        end

        local function OnArrowDown(_, key)
            if key == "UP" then
                StepHistory(1)
            elseif key == "DOWN" then
                StepHistory(-1)
            end
        end

        container:SetScript("OnKeyDown", OnArrowDown)
        eb:SetScript("OnKeyDown", OnArrowDown)

        eb:SetScript("OnTextChanged", function(self, isUserInput)
            if self.ignoreChange then return end

            local text = self:GetText() or ""
            local prev = self.prevText or ""

            if isUserInput then
                local changed, rest = TryParseChannelPrefix(text)
                if changed then
                    UpdateMultilineHeader()
                    self.ignoreChange = true
                    self:SetText(rest)
                    self.prevText = rest
                    self:SetCursorPosition(#rest)
                    self.ignoreChange = false
                    text = rest
                end
            end

            if isUserInput and (#text == #prev + 1) then
                local _, prevNL = string.gsub(prev, "\n", "\n")
                local _, currNL = string.gsub(text, "\n", "\n")

                if currNL > prevNL then
                    if not IsShiftKeyDown() then
                        self.ignoreChange = true
                        self:SetText(prev)
                        self.prevText = ""
                        self.ignoreChange = false

                        SubmitMultiline(self)
                        return
                    end
                end
            end

            self.prevText = text
            ResizeToText(text)
        end)

        eb:SetScript("OnEscapePressed", function(self)
            historyOffset = 0
            draftText = ""
            self.ignoreChange = true
            self:SetText("")
            self.prevText = ""
            self.ignoreChange = false
            CloseMultilineBox()
        end)

        multiFrame = container
        return container
    end

    local function OpenMultilineOver(srcBox)
        local mf = EnsureMultilineFrame()
        SaveChannelInfo(srcBox)

        historyOffset = 0
        draftText = ""

        local w = GetExactBoxWidth(srcBox)

        mf:ClearAllPoints()
        mf:SetWidth(w)
        mf:SetPoint("BOTTOMLEFT", srcBox, "BOTTOMLEFT", 0, 0)
        mf.editBox:SetWidth(math.max(100, w - 36))

        local existingText = srcBox:GetText() or ""
        local changed, stripped = TryParseChannelPrefix(existingText)
        if changed then
            existingText = stripped
        end

        UpdateMultilineHeader()

        isSwitchingToMultiline = true
        srcBox:ClearFocus()
        srcBox:Hide()
        isSwitchingToMultiline = false

        mf:Show()
        mf.editBox.ignoreChange = true
        mf.editBox:SetText(existingText)
        mf.editBox.prevText = existingText
        mf.editBox.ignoreChange = false

        mf.editBox:SetFocus()
        mf.editBox:SetCursorPosition(#existingText)

        AttachStarTo(mf)
    end

    -- ========================================================================
    -- Переключение режима при открытом чате
    -- ========================================================================
    ApplyModeToActiveChat = function()
        if not activeSourceBox then return end

        if IsMultilineEnabled() then
            OpenMultilineOver(activeSourceBox)
        else
            local text = ""
            if multiFrame and multiFrame:IsShown() then
                text = multiFrame.editBox:GetText() or ""
                multiFrame.editBox.ignoreChange = true
                multiFrame.editBox:SetText("")
                multiFrame.editBox.prevText = ""
                multiFrame.editBox.ignoreChange = false
                multiFrame.editBox:ClearFocus()
                multiFrame:Hide()
            end
            activeSourceBox:Show()
            activeSourceBox:SetFocus()
            activeSourceBox:SetText(text)
            activeSourceBox:SetCursorPosition(#text)
            AttachStarTo(activeSourceBox)
        end
    end

    -- ========================================================================
    -- Хуки на все ChatFrame*EditBox
    -- ========================================================================
    local function HookChatEditBox(editBox)
        if not editBox or hookedBoxes[editBox] then return end
        hookedBoxes[editBox] = true

        RestoreHistoryToEditBox(editBox)

        editBox:HookScript("OnShow", function(self)
            activeSourceBox = self
            SaveChannelInfo(self)
            if IsMultilineEnabled() then
                OpenMultilineOver(self)
            else
                AttachStarTo(self)
            end
        end)

        editBox:HookScript("OnHide", function(self)
            if isSwitchingToMultiline then return end
            if not (multiFrame and multiFrame:IsShown()) then
                if activeSourceBox == self then
                    activeSourceBox = nil
                end
                starBtn:Hide()
            end
        end)
    end

    local function ScanAllChatEditBoxes()
        for i = 1, (NUM_CHAT_WINDOWS or 10) do
            HookChatEditBox(_G["ChatFrame" .. i .. "EditBox"])
        end
        if ChatFrameEditBox then
            HookChatEditBox(ChatFrameEditBox)
        end
    end

    -- Инициализация хранилища и хуков
    EnsureStorage()
    ScanAllChatEditBoxes()

    if type(FCF_OpenNewWindow) == "function" then
        hooksecurefunc("FCF_OpenNewWindow", ScanAllChatEditBoxes)
    end

    NSQC4.SetModuleMeta("multiline_chat", {
        label   = "Мультилайн-чат",
        tooltip = "Добавляет кнопку '*' к строке чата для переключения многострочного ввода (Shift+Enter).",
        order   = 90,
    })

end)
