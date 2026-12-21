-- ============================================================================
-- NSQC4 / GuildBank / Trade
-- Учёт сделок (предметы и золото), сохранение баланса и отчёт в офицер-чат
-- ============================================================================

NSQC4.RegisterModule("guildbank", function()

    local GB = NSQC4.GuildBank

    local tradeState = {
        closedProcessed = false,
        partnerName     = nil,
        startMoney      = 0,
        bagSnapshot     = nil,
    }

    local function ResolvePartnerName()
        local npcName = UnitName("npc")
        if npcName and npcName ~= "Unknown Entity" then
            return npcName
        end
        local targetName = UnitName("target")
        if targetName and targetName ~= "Unknown Entity" then
            return targetName
        end
        return nil
    end

    local function ProcessCompletedTrade()
        if not tradeState.bagSnapshot then return end

        local beforeBags = tradeState.bagSnapshot
        local afterBags  = GB:ScanBagsSnapshot()

        local allLinks = {}
        for link in pairs(beforeBags) do allLinks[link] = true end
        for link in pairs(afterBags) do allLinks[link] = true end

        local totalGivenValue = 0
        local totalReceivedValue = 0

        for link in pairs(allLinks) do
            local diff = (afterBags[link] or 0) - (beforeBags[link] or 0)
            if diff ~= 0 then
                local price = GB:GetItemSellPrice(link)
                if diff < 0 then
                    totalGivenValue = totalGivenValue + (price * math.abs(diff))
                else
                    totalReceivedValue = totalReceivedValue + (price * diff)
                end
            end
        end

        local itemBalance = totalReceivedValue - totalGivenValue
        local moneyDiff   = GetMoney() - tradeState.startMoney
        local partnerName = tradeState.partnerName

        if partnerName and partnerName ~= "Unknown Entity" and GB:IsGuildBankCharacter() then
            local db = GB:EnsureStorage()
            db.balance[partnerName] = (db.balance[partnerName] or 0) + itemBalance
            db.gold[partnerName]    = (db.gold[partnerName] or 0) + moneyDiff

            local itemBalanceStr  = string.format("%.2f", itemBalance / 10000)
            local goldDiffStr     = string.format("%.2f", moneyDiff / 10000)
            local totalBalanceStr = string.format("%.2f", db.balance[partnerName] / 10000)
            local totalGoldStr    = string.format("%.2f", db.gold[partnerName] / 10000)

            SendChatMessage(
                string.format("[NSAuk] Сделка с %s Изм. предметов: %s. Всего: %s", partnerName, itemBalanceStr, totalBalanceStr),
                "OFFICER"
            )

            if moneyDiff >= 0 then
                SendChatMessage(
                    string.format("[NSAuk] Сделка с %s Получено золота: %s. Всего: %s", partnerName, goldDiffStr, totalGoldStr),
                    "OFFICER"
                )
            else
                SendChatMessage(
                    string.format("[NSAuk] Сделка с %s Отдано золота: %s. Всего: %s", partnerName, goldDiffStr, totalGoldStr),
                    "OFFICER"
                )
            end
        end

        tradeState.bagSnapshot = nil
    end

    local tradeFrame = CreateFrame("Frame")
    tradeFrame:RegisterEvent("TRADE_SHOW")
    tradeFrame:RegisterEvent("TRADE_CLOSED")
    tradeFrame:RegisterEvent("CHAT_MSG_SYSTEM")

    tradeFrame:SetScript("OnEvent", function(_, event)
        if event == "TRADE_SHOW" then
            tradeState.closedProcessed = false
            tradeState.partnerName     = ResolvePartnerName()
            tradeState.startMoney      = GetMoney()
            tradeState.bagSnapshot     = GB:ScanBagsSnapshot()

        elseif event == "TRADE_CLOSED" then
            if tradeState.closedProcessed then return end
            tradeState.closedProcessed = true

            local delayFrame = CreateFrame("Frame")
            local startTime = GetTime()
            delayFrame:SetScript("OnUpdate", function(self)
                if GetTime() - startTime < 1.0 then return end
                self:SetScript("OnUpdate", nil)
                self:Hide()
                ProcessCompletedTrade()
            end)
        end
    end)

end, 110)
