-- ============================================================================
-- NSQC4 / GuildBank / Sync
-- Сетевой обмен данными гильдбанка по CHAT_MSG_ADDON (канал GUILD)
-- ============================================================================

NSQC4.RegisterModule("guildbank", function()

    local GB = NSQC4.GuildBank

    local SEND_DELAY        = 0.05
    local SCAN_COOLDOWN     = 20
    local SCAN_FINISH_DELAY = 1.0

    GB.scanCooldown      = false
    GB.cooldownRemaining = 0
    GB.isScanning        = false
    GB.sendQueue         = {}
    GB.incomingBuffers   = {}

    local sendFrame       = nil
    local cooldownFrame   = nil
    local scanFinishFrame = nil

    local function SplitWords(str)
        local t = {}
        for word in string.gmatch(str, "%S+") do
            table.insert(t, word)
        end
        return t
    end

    function GB:FinalizeScan()
        if not self.isScanning then return end
        self.isScanning = false
        if self.UpdateScanButtonState then self:UpdateScanButtonState() end
        if self.SetStatusText then
            self:SetStatusText("Сканирование завершено", 0.2, 1, 0.2)
        end
        if self.RefreshDisplay then self:RefreshDisplay() end
    end

    function GB:StartCooldownTimer()
        self.scanCooldown = true
        self.cooldownRemaining = SCAN_COOLDOWN
        if self.UpdateScanButtonState then self:UpdateScanButtonState() end

        if not cooldownFrame then
            cooldownFrame = CreateFrame("Frame")
        end
        local startTime = GetTime()
        cooldownFrame:SetScript("OnUpdate", function(frame)
            local elapsed = GetTime() - startTime
            local remaining = math.ceil(SCAN_COOLDOWN - elapsed)
            GB.cooldownRemaining = math.max(0, remaining)
            if GB.UpdateScanButtonState then GB:UpdateScanButtonState() end

            if elapsed >= SCAN_COOLDOWN then
                GB.scanCooldown = false
                GB.cooldownRemaining = 0
                if GB.UpdateScanButtonState then GB:UpdateScanButtonState() end
                frame:SetScript("OnUpdate", nil)
                frame:Hide()
            end
        end)
        cooldownFrame:Show()
    end

    function GB:BroadcastGuildBankData(ownersList, requester)
        local myName = UnitName("player")
        if not ownersList or #ownersList == 0 then
            SendAddonMessage(self.PREFIX.END, myName .. " 0 " .. (requester or ""), "GUILD")
            return
        end

        local db = self:EnsureStorage()
        self.sendQueue = {}

        for _, ownerName in ipairs(ownersList) do
            local items = db.guildBanks[ownerName]
            if items and type(items) == "table" and #items > 0 then
                local consolidated = self:ConsolidateItems(items)
                local sortedItems  = self:SortItems(consolidated)
                local ts = (ownerName == myName)
                    and (db.guildBankVersions[myName] or time())
                    or  (db.guildBankVersions[ownerName] or 0)

                for _, entry in ipairs(sortedItems) do
                    local msg = string.format("%s %s %s %d", requester or "", ownerName, entry.link, entry.count)
                    table.insert(self.sendQueue, { prefix = self.PREFIX.DATA, message = msg })
                end
                table.insert(self.sendQueue, {
                    prefix  = self.PREFIX.END,
                    message = string.format("%s %s %d", requester or "", ownerName, ts),
                })
            end
        end

        if #self.sendQueue > 0 and not sendFrame then
            sendFrame = CreateFrame("Frame")
            local lastSend = 0
            sendFrame:SetScript("OnUpdate", function(sf)
                local now = GetTime()
                if now - lastSend >= SEND_DELAY then
                    if #GB.sendQueue > 0 then
                        local pkt = table.remove(GB.sendQueue, 1)
                        SendAddonMessage(pkt.prefix, pkt.message, "GUILD")
                        lastSend = now
                    else
                        sf:SetScript("OnUpdate", nil)
                        sf:Hide()
                        sendFrame = nil
                        if GB.isScanning then
                            GB:FinalizeScan()
                        end
                    end
                end
            end)
            sendFrame:Show()
        elseif #self.sendQueue == 0 and self.isScanning then
            self:FinalizeScan()
        end
    end

    function GB:OnScanRequestReceived(sender, requester)
        requester = requester or sender
        local db = self:EnsureStorage()
        local myName = UnitName("player")
        local isBank = self:IsGuildBankCharacter()
        local showBank = self:IsShowGuildBank()

        if not isBank and not showBank then return end

        local ownersToSend = {}
        local added = {}
        local function addOwner(name)
            if name and not added[name] then
                added[name] = true
                table.insert(ownersToSend, name)
            end
        end

        if isBank then
            self:BuildLocalItemList()
            self:UpdateGoldInTable()
            addOwner(myName)
        end

        if showBank then
            for ownerName, items in pairs(db.guildBanks) do
                if type(items) == "table" and #items > 0 then
                    addOwner(ownerName)
                end
            end
        end

        if requester and requester ~= myName then
            local reqItems = db.guildBanks[requester]
            if type(reqItems) == "table" and #reqItems > 0 then
                addOwner(requester)
            end
        end

        self:BroadcastGuildBankData(ownersToSend, requester)
    end

    function GB:ScanGuildBank()
        if self.scanCooldown then return end
        self.isScanning = true
        self.incomingBuffers = {}

        local myName = UnitName("player")
        if self.UpdateScanButtonState then self:UpdateScanButtonState() end
        if self.SetStatusText then
            self:SetStatusText("Отправка запроса на сканирование...", 1, 1, 0)
        end
        if self.ClearGrid then self:ClearGrid() end

        SendAddonMessage(self.PREFIX.SCAN, myName, "GUILD")
        if self:IsGuildBankCharacter() then
            self:BuildLocalItemList()
            self:UpdateGoldInTable()
        end
        self:OnScanRequestReceived(myName, myName)
        self:StartCooldownTimer()
    end

    -- Обработчик входящих сообщений аддона
    local chatFrame = CreateFrame("Frame")
    chatFrame:RegisterEvent("CHAT_MSG_ADDON")
    chatFrame:SetScript("OnEvent", function(_, _, prefix, message, channel, sender)
        if channel ~= "GUILD" then return end
        local myName = UnitName("player")
        if sender == myName then return end

        if prefix == GB.PREFIX.SCAN then
            GB:OnScanRequestReceived(sender, message)
            return
        end

        if prefix == GB.PREFIX.DATA then
            local parts = SplitWords(message)
            if #parts < 4 then return end
            local requester = parts[1]
            if requester ~= myName then return end

            local ownerName = parts[2]
            local count     = tonumber(parts[#parts])
            local itemLink  = table.concat(parts, " ", 3, #parts - 1)
            if not count or count <= 0 then return end

            local bufferKey = sender .. "_" .. ownerName
            local buffer = GB.incomingBuffers[bufferKey]
            if not buffer or buffer.finalized then
                buffer = { items = {}, finalized = false, sender = sender, owner = ownerName }
                GB.incomingBuffers[bufferKey] = buffer
            end

            local _, _, itemIDStr = string.find(itemLink, "item:(%d+):")
            local itemID = itemIDStr and tonumber(itemIDStr) or 0
            if (itemID and itemID > 0) or string.find(itemLink, "|Hgold:") then
                local found = false
                for _, entry in ipairs(buffer.items) do
                    if entry.link == itemLink then
                        entry.count = entry.count + count
                        found = true
                        break
                    end
                end
                if not found then
                    table.insert(buffer.items, { link = itemLink, id = itemID, count = count })
                end
            end
            return
        end

        if prefix == GB.PREFIX.END then
            local parts = SplitWords(message)
            if #parts < 3 then return end
            local requester = parts[1]
            if requester ~= myName then return end

            local ownerName = parts[2]
            local timestamp = tonumber(parts[3])
            if not ownerName or not timestamp then return end

            local bestBuffer, bestKey, bestCount = nil, nil, 0
            for key, buf in pairs(GB.incomingBuffers) do
                if buf.owner == ownerName and not buf.finalized and #buf.items > bestCount then
                    bestBuffer, bestKey, bestCount = buf, key, #buf.items
                end
            end

            if bestBuffer then
                local db = GB:EnsureStorage()
                local existingTs = db.guildBankVersions[ownerName] or 0
                local existingItems = db.guildBanks[ownerName]
                local existingCount = existingItems and #existingItems or 0
                local isFromOwner = (bestBuffer.sender == ownerName)

                local accepted = false
                if isFromOwner then
                    accepted = (timestamp >= existingTs)
                else
                    accepted = (timestamp > existingTs)
                        or (timestamp == existingTs and #bestBuffer.items > existingCount)
                end

                if accepted then
                    db.guildBanks[ownerName]          = bestBuffer.items
                    db.guildBankVersions[ownerName]   = timestamp
                    db.guildBankTimestamps[ownerName] = GetTime()
                    if GB.RefreshDisplay then GB:RefreshDisplay() end
                end
                GB.incomingBuffers[bestKey] = nil
            end

            if GB.isScanning and not scanFinishFrame then
                scanFinishFrame = CreateFrame("Frame")
                local startTime = GetTime()
                scanFinishFrame:SetScript("OnUpdate", function(sff)
                    if GetTime() - startTime >= SCAN_FINISH_DELAY then
                        GB:FinalizeScan()
                        sff:SetScript("OnUpdate", nil)
                        sff:Hide()
                        scanFinishFrame = nil
                    end
                end)
                scanFinishFrame:Show()
            end
            return
        end

        if prefix == GB.PREFIX.REMOVE then
            local db = GB:EnsureStorage()
            if db.guildBanks[message] then
                db.guildBanks[message] = {}
            end
            if GB.RefreshDisplay then GB:RefreshDisplay() end
            return
        end
    end)

end, 115)
