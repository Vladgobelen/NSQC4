-- ============================================================================
-- NSQC4 / GuildBank / UI
-- Интерфейс гильдбанка: окно, сетка предметов, поиск, тултипы и настройки
-- ============================================================================

NSQC4.RegisterModule("guildbank", function()

    local GB = NSQC4.GuildBank

    GB.itemFrames        = {}
    GB.ownershipData     = {}
    GB.currentFilterText = ""

    local CLASS_COLORS = {
        ["Оружие"]              = { r = 0.8, g = 0.1, b = 0.1 },
        ["Броня"]               = { r = 0.1, g = 0.5, b = 0.8 },
        ["Доспехи"]             = { r = 0.1, g = 0.5, b = 0.8 },
        ["Квестовые предметы"]  = { r = 0.8, g = 0.8, b = 0.1 },
        ["Реагенты"]            = { r = 0.5, g = 0.1, b = 0.5 },
        ["Расходуемые"]         = { r = 0.1, g = 0.8, b = 0.1 },
        ["Ресурсы"]             = { r = 0.8, g = 0.5, b = 0.1 },
        ["Товары для торговли"] = { r = 0.5, g = 0.5, b = 0.5 },
        ["Разное"]              = { r = 0.3, g = 0.3, b = 0.3 },
        ["Другое"]              = { r = 0.3, g = 0.3, b = 0.3 },
        ["Unknown"]             = { r = 0.2, g = 0.2, b = 0.2 },
    }

    local QUALITY_COLORS = {
        [0] = { r = 0.5,  g = 0.5,  b = 0.5  },
        [1] = { r = 1.0,  g = 1.0,  b = 1.0  },
        [2] = { r = 0.12, g = 1.0,  b = 0.0  },
        [3] = { r = 0.0,  g = 0.44, b = 0.87 },
        [4] = { r = 0.64, g = 0.21, b = 0.93 },
        [5] = { r = 1.0,  g = 0.5,  b = 0.0  },
        [6] = { r = 0.9,  g = 0.8,  b = 0.5  },
        [7] = { r = 0.9,  g = 0.8,  b = 0.5  },
    }

    local PLAYER_CLASS_HEX = {
        ["WARRIOR"]     = "|cffC79C6E", ["PALADIN"] = "|cffF58CBA",
        ["HUNTER"]      = "|cffABD473", ["ROGUE"]   = "|cffFFF569",
        ["PRIEST"]      = "|cffFFFFFF", ["DEATHKNIGHT"] = "|cffC41F3B",
        ["SHAMAN"]      = "|cff0070DE", ["MAGE"]    = "|cff69CCF0",
        ["WARLOCK"]     = "|cff9482C9", ["DRUID"]   = "|cffFF7D0A",
    }

    -- ========================================================================
    -- Хелпер скролл-области (аналогично Course/UI.lua)
    -- ========================================================================
    local function CreateScrollArea(parent, contentWidth, anchorTop, offsetX, offsetY, bottomX, bottomY)
        local scrollFrame = CreateFrame("ScrollFrame", nil, parent)
        scrollFrame:SetPoint("TOPLEFT", anchorTop, "BOTTOMLEFT", offsetX, offsetY)
        scrollFrame:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", bottomX, bottomY)

        local content = CreateFrame("Frame", nil, scrollFrame)
        content:SetWidth(contentWidth)
        content:SetHeight(100)
        content:SetPoint("TOPLEFT", scrollFrame, "TOPLEFT", 0, 0)

        scrollFrame:SetScrollChild(content)

        local bar = CreateFrame("Slider", nil, parent)
        bar:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -10, -70)
        bar:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -10, bottomY)
        bar:SetWidth(16)
        bar:SetOrientation("VERTICAL")
        bar:SetThumbTexture("Interface\\Buttons\\UI-ScrollBar-Knob")
        bar:SetMinMaxValues(0, 0)
        bar:SetValueStep(1)
        bar:SetValue(0)

        local scrollBg = bar:CreateTexture(nil, "BACKGROUND")
        scrollBg:SetAllPoints(bar)
        scrollBg:SetTexture(0.15, 0.15, 0.20, 1)

        bar:SetScript("OnValueChanged", function(_, value)
            content:ClearAllPoints()
            content:SetPoint("TOPLEFT", scrollFrame, "TOPLEFT", 0, value)
        end)

        scrollFrame:EnableMouseWheel(true)
        scrollFrame:SetScript("OnMouseWheel", function(_, delta)
            local _, maxScroll = bar:GetMinMaxValues()
            local value = math.max(0, math.min(bar:GetValue() - delta * 36, maxScroll))
            bar:SetValue(value)
        end)

        return scrollFrame, content, bar
    end

    local function UpdateScroll(scrollFrame, content, bar)
        if not scrollFrame or not content or not bar then return end
        local maxScroll = math.max(0, (content:GetHeight() or 0) - (scrollFrame:GetHeight() or 1))
        bar:SetMinMaxValues(0, maxScroll)

        local value = bar:GetValue()
        if value > maxScroll then value = maxScroll end
        if value < 0 then value = 0 end
        if value ~= bar:GetValue() then
            bar:SetValue(value)
        end

        content:ClearAllPoints()
        content:SetPoint("TOPLEFT", scrollFrame, "TOPLEFT", 0, value)

        if maxScroll > 0 then
            bar:Show()
        else
            bar:Hide()
        end
    end

    local function ResetScroll(scrollFrame, content, bar)
        if not scrollFrame or not content or not bar then return end
        bar:SetValue(0)
        content:ClearAllPoints()
        content:SetPoint("TOPLEFT", scrollFrame, "TOPLEFT", 0, 0)
    end

    -- ========================================================================
    -- Статус и кнопка сканирования
    -- ========================================================================
    function GB:SetStatusText(text, r, g, b)
        if not self.statusText then return end
        self.statusText:SetText(text or "")
        if r and g and b then
            self.statusText:SetTextColor(r, g, b)
        end
    end

    function GB:UpdateScanButtonState()
        if not self.scanBtn then return end
        if self.isScanning then
            self.scanBtn:Disable()
            self.scanBtn:SetText("Сканирую...")
        elseif self.scanCooldown then
            self.scanBtn:Disable()
            self.scanBtn:SetText(string.format("Ждите %d сек", self.cooldownRemaining or 0))
        else
            self.scanBtn:Enable()
            self.scanBtn:SetText("Просканировать")
        end
    end

    function GB:GetItemOwners(itemKey)
        if not self.ownershipData or not self.ownershipData[itemKey] then return nil end
        local owners = {}
        for _, ownerData in ipairs(self.ownershipData[itemKey]) do
            table.insert(owners, ownerData)
        end
        table.sort(owners, function(a, b) return a.count > b.count end)
        return owners
    end

    function GB:ClearGrid()
        for _, frame in ipairs(self.itemFrames) do
            if frame and frame.Hide then
                frame:Hide()
                frame:SetParent(nil)
            end
        end
        self.itemFrames = {}
        if self.gridList then
            self.gridList:SetHeight(1)
            ResetScroll(self.gridContainer, self.gridList, self.gridScrollbar)
            UpdateScroll(self.gridContainer, self.gridList, self.gridScrollbar)
        end
    end

    -- ========================================================================
    -- Отрисовка сетки предметов
    -- ========================================================================
    function GB:DisplayItems(itemData)
        self:ClearGrid()
        if #itemData == 0 then
            self:SetStatusText("Не найдено предметов в гильдбанках", 1, 0.5, 0.5)
            return
        end

        local itemsPerRow = 15
        local cellSize = 40
        local yPos = 4
        local lastClass, lastSubclass = nil, nil
        local classSeparatorAdded = false
        local displayedCount = 0
        local seenLinks = {}

        for _, entry in ipairs(itemData) do
            local isGold = string.find(entry.link or "", "|Hgold:")
            if not isGold and not seenLinks[entry.link] then
                seenLinks[entry.link] = true

                local row = math.floor(displayedCount / itemsPerRow)
                local col = displayedCount % itemsPerRow
                if row > 0 and col == 0 then
                    yPos = yPos + cellSize
                    classSeparatorAdded = false
                end

                local _, _, quality, _, _, class, subclass, _, _, texture = GetItemInfo(entry.link or entry.id)
                class = class or "Unknown"
                subclass = subclass or "Unknown"
                quality = quality or 0

                if lastClass ~= nil and class ~= lastClass and not classSeparatorAdded then
                    yPos = yPos + 5
                    classSeparatorAdded = true
                elseif lastClass ~= nil and class == lastClass and subclass ~= lastSubclass and not classSeparatorAdded then
                    yPos = yPos + 2
                    classSeparatorAdded = true
                end
                lastClass = class
                lastSubclass = subclass

                local btn = CreateFrame("Button", nil, self.gridList)
                btn:SetSize(36, 36)
                btn:SetPoint("TOPLEFT", self.gridList, "TOPLEFT", col * cellSize + 6, -yPos)
                btn.itemID   = entry.id
                btn.itemLink = entry.link
                btn.count    = entry.count
                btn.class    = class

                local bg = btn:CreateTexture(nil, "BACKGROUND")
                bg:SetAllPoints(btn)
                bg:SetTexture("Interface\\Buttons\\WHITE8X8")
                local cc = CLASS_COLORS[class] or { r = 0.1, g = 0.1, b = 0.1 }
                bg:SetVertexColor(cc.r * 0.3, cc.g * 0.3, cc.b * 0.3, 0.8)
                btn.bg = bg

                local border = btn:CreateTexture(nil, "BORDER")
                border:SetSize(38, 38)
                border:SetPoint("CENTER", btn, "CENTER")
                border:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
                border:SetBlendMode("ADD")
                border:SetAlpha(0.5)
                local qc = QUALITY_COLORS[quality] or { r = 0.5, g = 0.5, b = 0.5 }
                border:SetVertexColor(qc.r, qc.g, qc.b, 0.7)

                local icon = btn:CreateTexture(nil, "ARTWORK")
                icon:SetSize(34, 34)
                icon:SetPoint("CENTER", btn, "CENTER")
                icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
                if texture then
                    icon:SetTexture(texture)
                else
                    icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
                    if entry.id then GetItemInfo(entry.id) end
                end

                if entry.count > 1 then
                    local countText = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
                    countText:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 2)
                    countText:SetText(entry.count)
                    countText:SetTextColor(1, 1, 0)
                end

                btn:SetScript("OnEnter", function(f)
                    f.bg:SetVertexColor(0.3, 0.3, 0.5, 1.0)
                    GameTooltip:SetOwner(f, "ANCHOR_TOPRIGHT")
                    if f.itemLink and not string.find(f.itemLink, "|Hgold:") then
                        GameTooltip:SetHyperlink(f.itemLink)
                    else
                        GameTooltip:SetText(f.itemLink or "Золото", 1, 1, 1)
                        GameTooltip:AddLine(string.format("Количество: %d", f.count or 0), 1, 1, 0)
                    end
                    if f.count and f.count > 1 and not string.find(f.itemLink or "", "|Hgold:") then
                        GameTooltip:AddLine(string.format("Всего в гильдбанке: %d", f.count), 1, 1, 0)
                    end
                    local owners = GB:GetItemOwners(f.itemLink or f.itemID)
                    if owners and #owners > 0 then
                        GameTooltip:AddLine(" ")
                        GameTooltip:AddLine("Находится у:", 0.8, 0.8, 1.0)
                        for i, ownerData in ipairs(owners) do
                            if i <= 5 then
                                local _, playerClass = UnitClass(ownerData.name)
                                local hex = (playerClass and PLAYER_CLASS_HEX[playerClass]) or "|cffffffff"
                                GameTooltip:AddLine(string.format("  %s%s|r - %d", hex, ownerData.name, ownerData.count), 1, 1, 1)
                            else
                                GameTooltip:AddLine(string.format("  ... и еще %d игроков", #owners - 5), 0.7, 0.7, 0.7)
                                break
                            end
                        end
                    end
                    GameTooltip:Show()
                end)

                btn:SetScript("OnLeave", function(f)
                    local c = CLASS_COLORS[f.class or "Unknown"] or { r = 0.1, g = 0.1, b = 0.1 }
                    f.bg:SetVertexColor(c.r * 0.3, c.g * 0.3, c.b * 0.3, 0.8)
                    GameTooltip:Hide()
                end)

                btn:SetScript("OnClick", function(f, button)
                    if button == "LeftButton" and f.itemLink and not string.find(f.itemLink, "|Hgold:") then
                        ChatEdit_InsertLink(f.itemLink)
                    end
                end)

                table.insert(self.itemFrames, btn)
                displayedCount = displayedCount + 1
            end
        end

        local totalHeight = yPos + cellSize + 8
        self.gridList:SetHeight(math.max(100, totalHeight))
        ResetScroll(self.gridContainer, self.gridList, self.gridScrollbar)
        UpdateScroll(self.gridContainer, self.gridList, self.gridScrollbar)

        -- Статистика
        local totalItems, uniqueItems = 0, 0
        local classCounts = {}
        for _, entry in ipairs(itemData) do
            if not string.find(entry.link or "", "|Hgold:") and seenLinks[entry.link] then
                totalItems  = totalItems + entry.count
                uniqueItems = uniqueItems + 1
                local _, _, _, _, _, class = GetItemInfo(entry.link or entry.id)
                class = class or "Unknown"
                classCounts[class] = (classCounts[class] or 0) + 1
            end
        end

        local statsText = string.format("%d (уникальных: %d)", totalItems, uniqueItems)
        local mainClasses = { "Оружие", "Броня", "Доспехи", "Ресурсы", "Расходуемые", "Квестовые предметы" }
        local classStats, isMain = {}, {}
        for _, cn in ipairs(mainClasses) do
            isMain[cn] = true
            if classCounts[cn] then
                table.insert(classStats, string.format("%s: %d", cn, classCounts[cn]))
            end
        end
        local otherCount = 0
        for cn, count in pairs(classCounts) do
            if not isMain[cn] and cn ~= "Unknown" then
                otherCount = otherCount + count
            end
        end
        if otherCount > 0 then
            table.insert(classStats, string.format("Другое: %d", otherCount))
        end
        if #classStats > 0 then
            statsText = statsText .. " [" .. table.concat(classStats, ", ") .. "]"
        end
        self:SetStatusText(statsText, 0.2, 1, 0.2)
    end

    -- ========================================================================
    -- Обновление отображения и фильтрация
    -- ========================================================================
    function GB:RefreshDisplay()
        if not self.frame or not self.frame:IsShown() then return end

        local allItems, ownershipMap = self:GetAllAggregatedItems()
        self.ownershipData = ownershipMap
        local consolidated = self:ConsolidateItems(allItems)
        local sortedItems  = self:SortItems(consolidated)

        local filterText = self.currentFilterText or ""
        local filteredItems = {}
        if filterText ~= "" then
            local lowerFilter = string.lower(filterText)
            for _, entry in ipairs(sortedItems) do
                local itemName = "Золото"
                if entry.link and not string.find(entry.link, "|Hgold:") then
                    itemName = GetItemInfo(entry.link or entry.id) or ""
                end
                if string.find(string.lower(itemName), lowerFilter, 1, true) then
                    table.insert(filteredItems, entry)
                end
            end
        else
            filteredItems = sortedItems
        end

        local totalGold = 0
        for _, entry in ipairs(filteredItems) do
            if entry.link and string.find(entry.link, "|Hgold:") then
                totalGold = totalGold + (entry.count or 0)
            end
        end
        local goldStr = string.format(" | Золото: %.2f", totalGold / 10000)

        if #filteredItems > 0 then
            self:DisplayItems(filteredItems)
            if self.statusText then
                local cur = self.statusText:GetText() or ""
                if not string.find(cur, "Золото") then
                    self.statusText:SetText(cur .. goldStr)
                end
            end
        else
            self:ClearGrid()
            if filterText ~= "" then
                self:SetStatusText("По запросу '" .. filterText .. "' ничего не найдено" .. goldStr, 1, 0.5, 0.5)
            else
                self:SetStatusText("Нет данных в гильдбанках" .. goldStr, 1, 0.5, 0.5)
            end
        end
    end

    -- ========================================================================
    -- Боковая панель настроек
    -- ========================================================================
    function GB:CreateSettingsPanel(parentFrame)
        local panel = CreateFrame("Frame", "NSQC4GuildBankSettingsPanel", parentFrame)
        panel:SetSize(185, 115)
        panel:SetPoint("TOPRIGHT", parentFrame, "TOPLEFT", -4, 0)
        panel:SetBackdrop({
            bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 16,
            insets = { left = 5, right = 5, top = 5, bottom = 5 },
        })
        panel:SetBackdropColor(0.05, 0.05, 0.05, 0.92)
        panel:Hide()
        self.settingsPanel = panel

        local clearBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        clearBtn:SetSize(165, 22)
        clearBtn:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -10)
        clearBtn:SetText("Очистить")
        clearBtn:SetScript("OnEnter", function(btn)
            GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
            GameTooltip:SetText("Очистить локально", 1, 0, 0)
            GameTooltip:AddLine("Удалить ТОЛЬКО ваши локальные таблицы", 0.7, 0.7, 0.7, true)
            GameTooltip:AddLine("Без отправки сигнала в гильдию", 0.7, 0.7, 0.7, true)
            GameTooltip:Show()
        end)
        clearBtn:SetScript("OnLeave", GameTooltip_Hide)
        clearBtn:SetScript("OnClick", function()
            GB:ClearLocalTablesOnly()
        end)

        local cbDisplay = CreateFrame("CheckButton", nil, panel, "InterfaceOptionsCheckButtonTemplate")
        cbDisplay:SetSize(24, 24)
        cbDisplay:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -38)
        local cbDisplayText = cbDisplay:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cbDisplayText:SetPoint("LEFT", cbDisplay, "RIGHT", 2, 0)
        cbDisplayText:SetText("Отображать гильдбанк")
        cbDisplay:SetScript("OnClick", function(cb)
            local checked = cb:GetChecked() and true or false
            GB:SetShowGuildBank(checked)
            if checked then
                GB:SetStatusText("Гильдбанк отображается для других игроков", 0.2, 0.8, 1)
            else
                GB:SetStatusText("Гильдбанк скрыт от других игроков", 1, 0.5, 0.2)
            end
        end)
        cbDisplay:SetScript("OnEnter", function(cb)
            GameTooltip:SetOwner(cb, "ANCHOR_RIGHT")
            GameTooltip:SetText("Отображать гильдбанк", 1, 1, 1)
            GameTooltip:AddLine("При запросе будут отдаваться таблицы всех сохранённых гильдбанков", 0.7, 0.7, 0.7, true)
            GameTooltip:Show()
        end)
        cbDisplay:SetScript("OnLeave", GameTooltip_Hide)
        self.checkboxDisplay = cbDisplay

        local cbBank = CreateFrame("CheckButton", nil, panel, "InterfaceOptionsCheckButtonTemplate")
        cbBank:SetSize(24, 24)
        cbBank:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -66)
        local cbBankText = cbBank:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cbBankText:SetPoint("LEFT", cbBank, "RIGHT", 2, 0)
        cbBankText:SetText("Сделать гильдбанком")
        cbBank:SetScript("OnClick", function(cb)
            local checked = cb:GetChecked() and true or false
            local ok = GB:SetGuildBankCharacter(checked)
            if not ok then
                cb:SetChecked(false)
                return
            end
            if checked then
                GB:SetStatusText("Персонаж активирован как точка гильдбанка", 0.2, 1, 0.2)
            else
                GB:SetStatusText("Персонаж деактивирован как точка гильдбанка", 1, 0.2, 0.2)
            end
        end)
        cbBank:SetScript("OnEnter", function(cb)
            GameTooltip:SetOwner(cb, "ANCHOR_RIGHT")
            GameTooltip:SetText("Активировать персонажа как точку гильдбанка", 1, 1, 1)
            GameTooltip:AddLine("Предметы из сумок и банка будут автоматически добавляться в общую таблицу", 0.7, 0.7, 0.7, true)
            GameTooltip:Show()
        end)
        cbBank:SetScript("OnLeave", GameTooltip_Hide)
        self.checkboxBank = cbBank
    end

    function GB:ToggleSettingsPanel()
        if not self.settingsPanel then return end
        if self.settingsPanel:IsShown() then
            self.settingsPanel:Hide()
            if self.settingsBtn then self.settingsBtn:SetText("<") end
        else
            self.settingsPanel:Show()
            if self.settingsBtn then self.settingsBtn:SetText(">") end
        end
    end

    -- ========================================================================
    -- Главное окно
    -- ========================================================================
    function GB:CreateUI()
        if self.frame then return self.frame end

        local frame = CreateFrame("Frame", "NSQC4GuildBankFrame", UIParent)
        frame:SetSize(670, 380)
        frame:SetPoint("CENTER", UIParent, "CENTER")
        frame:SetFrameStrata("HIGH")
        frame:EnableMouse(true)
        frame:SetMovable(true)
        frame:SetClampedToScreen(true)
        frame:RegisterForDrag("LeftButton")
        frame:SetScript("OnDragStart", frame.StartMoving)
        frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
        frame:SetBackdrop({
            bgFile   = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 32, edgeSize = 32,
            insets = { left = 8, right = 8, top = 8, bottom = 8 },
        })
        frame:Hide()
        self.frame = frame

        local settingsBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        settingsBtn:SetSize(24, 24)
        settingsBtn:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -10)
        settingsBtn:SetText("<")
        settingsBtn:SetScript("OnClick", function() GB:ToggleSettingsPanel() end)
        self.settingsBtn = settingsBtn

        local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("LEFT", settingsBtn, "RIGHT", 8, 0)
        title:SetText('Гильдбанк "Ночной Стражи"')
        title:SetTextColor(0.2, 0.8, 1)

        local scanBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        scanBtn:SetSize(120, 24)
        scanBtn:SetPoint("LEFT", title, "RIGHT", 12, 0)
        scanBtn:SetText("Просканировать")
        scanBtn:SetScript("OnClick", function()
            if not GB.scanCooldown then GB:ScanGuildBank() end
        end)
        self.scanBtn = scanBtn

        local closeBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        closeBtn:SetSize(24, 24)
        closeBtn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10, -10)
        closeBtn:SetText("X")
        closeBtn:SetScript("OnClick", function() GB:Hide() end)

        local searchEditBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
        searchEditBox:SetSize(630, 20)
        searchEditBox:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, -40)
        searchEditBox:SetAutoFocus(false)
        searchEditBox:SetMaxLetters(50)
        searchEditBox:SetScript("OnTextChanged", function(eb, userInput)
            if userInput then
                GB.currentFilterText = eb:GetText() or ""
                GB:RefreshDisplay()
            end
        end)
        searchEditBox:SetScript("OnEnterPressed", function(eb) eb:ClearFocus() end)
        self.searchEditBox = searchEditBox

        -- Подложка под область сетки
        local gridBackdrop = CreateFrame("Frame", nil, frame)
        gridBackdrop:SetPoint("TOPLEFT", searchEditBox, "BOTTOMLEFT", -6, -6)
        gridBackdrop:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -30, 26)
        gridBackdrop:SetBackdrop({
            bgFile   = "Interface\\ChatFrame\\ChatFrameBackground",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 16,
            insets = { left = 5, right = 5, top = 5, bottom = 5 },
        })
        gridBackdrop:SetBackdropColor(0.06, 0.06, 0.06, 1.0)
        gridBackdrop:SetBackdropBorderColor(0.45, 0.45, 0.45, 1.0)

        -- Скролл-область и кастомный слайдер (без UIPanelScrollBarTemplate)
        local gridContainer, gridList, scrollbar = CreateScrollArea(
            frame,
            612,
            searchEditBox,
            -2,
            -10,
            -34,
            30
        )
        scrollbar:ClearAllPoints()
        scrollbar:SetPoint("TOPRIGHT", gridBackdrop, "TOPRIGHT", 18, -2)
        scrollbar:SetPoint("BOTTOMRIGHT", gridBackdrop, "BOTTOMRIGHT", 18, 2)
        scrollbar:Hide()

        self.gridContainer = gridContainer
        self.gridList      = gridList
        self.gridScrollbar = scrollbar

        local statusText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        statusText:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 16, 10)
        statusText:SetText("Инициализация...")
        statusText:SetTextColor(0.7, 0.7, 0.7)
        self.statusText = statusText

        self:CreateSettingsPanel(frame)

        frame:SetScript("OnShow", function()
            local isBank   = GB:IsGuildBankCharacter()
            local showBank = GB:IsShowGuildBank()

            GB.checkboxBank:SetChecked(isBank)
            GB.checkboxDisplay:SetChecked(showBank)
            GB:UpdateScanButtonState()

            if isBank then
                GB:SetStatusText("Персонаж активирован как точка гильдбанка", 0.2, 1, 0.2)
            else
                GB:SetStatusText("Нет данных. Нажмите 'Просканировать'", 0.7, 0.7, 0.7)
            end
            GB:RefreshDisplay()
        end)

        return frame
    end

    function GB:Show()
        if not self.frame then self:CreateUI() end
        self.frame:Show()
        self.frame:Raise()
    end

    function GB:Hide()
        if self.frame then self.frame:Hide() end
        if self.settingsPanel then self.settingsPanel:Hide() end
    end

    function GB:Toggle()
        if self.frame and self.frame:IsShown() then
            self:Hide()
        else
            self:Show()
        end
    end

end, 120)
