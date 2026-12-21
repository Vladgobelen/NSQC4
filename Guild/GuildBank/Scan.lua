-- ============================================================================
-- NSQC4 / GuildBank / Scan
-- Сканирование инвентаря, банка, золота и сортировка данных
-- ============================================================================

NSQC4.RegisterModule("guildbank", function()

    local GB = NSQC4.GuildBank
    local AUTO_SCAN_DELAY = 0.1
    local BANK_BAGS = { -1, 5, 6, 7, 8, 9, 10, 11 }

    local CLASS_ORDER = {
        ["Оружие"] = 1, ["Броня"] = 2, ["Доспехи"] = 2, ["Квестовые предметы"] = 3,
        ["Реагенты"] = 4, ["Расходуемые"] = 5, ["Ресурсы"] = 6, ["Товары для торговли"] = 7,
        ["Разное"] = 8, ["Другое"] = 8, ["Unknown"] = 999,
    }

    function GB:ScanBagsSnapshot()
        local snapshot = {}
        local totalCount = 0
        for bag = 0, 4 do
            local numSlots = GetContainerNumSlots(bag)
            if numSlots and numSlots > 0 then
                for slot = 1, numSlots do
                    local link = GetContainerItemLink(bag, slot)
                    if link then
                        local _, count = GetContainerItemInfo(bag, slot)
                        count = count or 1
                        snapshot[link] = (snapshot[link] or 0) + count
                        totalCount = totalCount + count
                    end
                end
            end
        end
        return snapshot, totalCount
    end

    function GB:UpdateCharacterTable(charName, currentItems, source)
        local db = self:EnsureStorage()
        db.guildBanks[charName] = db.guildBanks[charName] or {}

        local existingMap = {}
        for _, entry in ipairs(db.guildBanks[charName]) do
            if entry.link then
                existingMap[entry.link] = entry.count
            end
        end
        for link, count in pairs(currentItems) do
            existingMap[link] = count
        end

        local newTable = {}
        for link, count in pairs(existingMap) do
            if count > 0 then
                local _, _, itemIDStr = string.find(link, "item:(%d+):")
                local itemID = itemIDStr and tonumber(itemIDStr)
                if itemID and itemID > 0 then
                    table.insert(newTable, { link = link, id = itemID, count = count, source = source })
                end
            end
        end
        db.guildBanks[charName] = newTable
        db.guildBankTimestamps[charName] = GetTime()
    end

    function GB:ScanBagsToTable()
        local myName = UnitName("player")
        local currentItems = self:ScanBagsSnapshot()
        self:UpdateCharacterTable(myName, currentItems, "bags")
    end

    function GB:ScanBankToTable()
        if not BankFrame or not BankFrame:IsShown() then
            self.pendingBankScan = false
            return
        end
        local myName = UnitName("player")
        local currentItems = {}
        for _, bag in ipairs(BANK_BAGS) do
            local numSlots = GetContainerNumSlots(bag)
            if numSlots and numSlots > 0 then
                for slot = 1, numSlots do
                    local link = GetContainerItemLink(bag, slot)
                    if link then
                        local _, count = GetContainerItemInfo(bag, slot)
                        count = count or 1
                        currentItems[link] = (currentItems[link] or 0) + count
                    end
                end
            end
        end
        self:UpdateCharacterTable(myName, currentItems, "bank")
    end

    function GB:UpdateGoldInTable()
        if not self:IsGuildBankCharacter() then return end
        local db = self:EnsureStorage()
        local myName = UnitName("player")
        local gold = GetMoney()
        local goldLink = "|Hgold:0|h[Золото]|h"

        db.guildBanks[myName] = db.guildBanks[myName] or {}
        for _, entry in ipairs(db.guildBanks[myName]) do
            if entry.link and string.find(entry.link, "|Hgold:") then
                entry.count = gold
                entry.id = 999999
                db.guildBankTimestamps[myName] = GetTime()
                return
            end
        end

        table.insert(db.guildBanks[myName], {
            link = goldLink, id = 999999, count = gold, source = "gold"
        })
        db.guildBankTimestamps[myName] = GetTime()
    end

    function GB:BuildLocalItemList()
        local db = self:EnsureStorage()
        local myName = UnitName("player")
        local tempMap = {}

        local function collectFromBag(bag, source)
            local numSlots = GetContainerNumSlots(bag)
            if not numSlots or numSlots <= 0 then return end
            for slot = 1, numSlots do
                local itemLink = GetContainerItemLink(bag, slot)
                if itemLink then
                    local _, count = GetContainerItemInfo(bag, slot)
                    if not count or count == 0 then count = 1 end
                    local _, _, itemIDStr = string.find(itemLink, "item:(%d+):")
                    local itemID = itemIDStr and tonumber(itemIDStr)
                    if itemID and itemID > 0 then
                        if not tempMap[itemLink] then
                            tempMap[itemLink] = { link = itemLink, id = itemID, count = 0, source = source }
                        end
                        tempMap[itemLink].count = tempMap[itemLink].count + count
                    end
                end
            end
        end

        for bag = 0, 4 do collectFromBag(bag, "bags") end
        for _, bag in ipairs(BANK_BAGS) do collectFromBag(bag, "bank") end

        local myItems = {}
        for _, entry in pairs(tempMap) do
            table.insert(myItems, entry)
        end

        db.guildBanks[myName] = myItems
        local now = time()
        db.guildBankTimestamps[myName] = now
        db.guildBankVersions[myName] = now
    end

    function GB:ConsolidateItems(items)
        local map = {}
        for _, entry in ipairs(items) do
            if entry and entry.link then
                if not map[entry.link] then
                    map[entry.link] = { link = entry.link, id = entry.id, count = 0 }
                end
                map[entry.link].count = map[entry.link].count + (entry.count or 0)
            end
        end
        local result = {}
        for _, v in pairs(map) do
            table.insert(result, v)
        end
        return result
    end

    function GB:AggregateItems(itemTables)
        local tempMap = {}
        local ownershipMap = {}
        for ownerName, items in pairs(itemTables) do
            if type(items) == "table" then
                for _, entry in ipairs(items) do
                    if entry and entry.link and entry.count then
                        tempMap[entry.link] = (tempMap[entry.link] or 0) + entry.count
                        ownershipMap[entry.link] = ownershipMap[entry.link] or {}
                        local found = false
                        for _, o in ipairs(ownershipMap[entry.link]) do
                            if o.name == ownerName then
                                o.count = (o.count or 0) + entry.count
                                found = true
                                break
                            end
                        end
                        if not found then
                            table.insert(ownershipMap[entry.link], { name = ownerName, count = entry.count })
                        end
                    end
                end
            end
        end

        local aggregated = {}
        for link, totalCount in pairs(tempMap) do
            local _, _, itemIDStr = string.find(link, "item:(%d+):")
            local itemID = itemIDStr and tonumber(itemIDStr) or 0
            table.insert(aggregated, { link = link, id = itemID, count = totalCount })
        end
        return aggregated, ownershipMap
    end

    function GB:GetAllAggregatedItems()
        local db = self:EnsureStorage()
        local allBanks = {}
        for playerName, items in pairs(db.guildBanks) do
            if type(items) == "table" and #items > 0 then
                allBanks[playerName] = items
            end
        end
        if next(allBanks) then
            return self:AggregateItems(allBanks)
        end
        return {}, {}
    end

    function GB:SortItems(itemData)
        local infoList = {}
        for _, entry in ipairs(itemData) do
            local itemID = entry.id
            local itemLink = entry.link
            local name, link, quality, iLevel, reqLevel, class, subclass, _, _, texture, sellPrice

            if string.find(itemLink or "", "|Hgold:") then
                name, quality, class, subclass, sellPrice, iLevel, reqLevel = "Золото", 5, "Разное", "Валюта", entry.count, 0, 0
            else
                name, link, quality, iLevel, reqLevel, class, subclass, _, _, texture, sellPrice = GetItemInfo(itemLink or itemID)
                if not name and itemID then GetItemInfo(itemID) end
            end

            class = class or "Unknown"
            local normalizedClass = class
            if CLASS_ORDER[class] == nil then
                for knownClass in pairs(CLASS_ORDER) do
                    if string.find(class, knownClass) or string.find(knownClass, class) then
                        normalizedClass = knownClass
                        break
                    end
                end
            end

            table.insert(infoList, {
                id         = itemID,
                link       = itemLink or link,
                count      = entry.count,
                class      = normalizedClass,
                subclass   = subclass or "Unknown",
                classOrder = CLASS_ORDER[normalizedClass] or 999,
                quality    = quality or 0,
                name       = name or ("Item: " .. tostring(itemID)),
                sellPrice  = sellPrice or 0,
                sortLevel  = reqLevel or 0,
            })
        end

        table.sort(infoList, function(a, b)
            if a.classOrder ~= b.classOrder then return a.classOrder < b.classOrder end
            if a.class ~= b.class then return a.class < b.class end
            if a.subclass ~= b.subclass then return a.subclass < b.subclass end
            if a.quality ~= b.quality then return a.quality > b.quality end
            if a.sortLevel ~= b.sortLevel then return a.sortLevel < b.sortLevel end
            if a.name ~= b.name then return a.name < b.name end
            return a.id < b.id
        end)

        local sorted = {}
        for _, info in ipairs(infoList) do
            table.insert(sorted, { link = info.link, id = info.id, count = info.count })
        end
        return sorted
    end

    -- Авто-сканирование событий сумок/банка/золота
    local scanFrame = CreateFrame("Frame")
    scanFrame:RegisterEvent("BAG_UPDATE")
    scanFrame:RegisterEvent("BAG_UPDATE_COOLDOWN")
    scanFrame:RegisterEvent("ITEM_PUSH")
    scanFrame:RegisterEvent("PLAYER_MONEY")
    scanFrame:RegisterEvent("BANKFRAME_OPENED")

    local function ScheduleScan(mode)
        if mode == "bag" and GB.pendingBagScan then return end
        if mode == "bank" and GB.pendingBankScan then return end
        if mode == "bag" then GB.pendingBagScan = true else GB.pendingBankScan = true end

        local f = CreateFrame("Frame")
        local startTime = GetTime()
        f:SetScript("OnUpdate", function(self)
            if GetTime() - startTime < AUTO_SCAN_DELAY then return end
            self:SetScript("OnUpdate", nil)
            self:Hide()
            if mode == "bag" then
                GB.pendingBagScan = false
                GB:ScanBagsToTable()
            else
                GB.pendingBankScan = false
                GB:ScanBankToTable()
            end
        end)
    end

    scanFrame:SetScript("OnEvent", function(_, event, arg1)
        if not GB:IsGuildBankCharacter() then return end
        if event == "BAG_UPDATE" then
            if arg1 and arg1 >= 0 and arg1 <= 4 then ScheduleScan("bag") end
        elseif event == "ITEM_PUSH" or event == "BAG_UPDATE_COOLDOWN" then
            ScheduleScan("bag")
        elseif event == "BANKFRAME_OPENED" then
            ScheduleScan("bank")
        elseif event == "PLAYER_MONEY" then
            GB:UpdateGoldInTable()
        end
    end)

end, 105)
