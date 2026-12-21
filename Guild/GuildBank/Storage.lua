-- ============================================================================
-- NSQC4 / GuildBank / Storage
-- Инициализация хранилища nsDbc4.guildbank, константы и настройки
-- ============================================================================

NSQC4.RegisterModule("guildbank", function()

    local GB = NSQC4.GuildBank or {}
    NSQC4.GuildBank = GB

    GB.ALLOWED_NAMES = {
        ["Нсбанкодин"] = true,
    }

    GB.PREFIX = {
        END    = "ns_GBEnd_C",
        SCAN   = "ns_ScanGB_C",
        DATA   = "ns_MyGb_C",
        REMOVE = "ns_GBRemove_C",
        UPDATE = "ns_GBUpdate_C",
    }

    GB.PRICE_MULTIPLIERS = {
        byClass = {
            ["Символы"] = { fixedPrice = 10000 },
        },
        bySubclass = {
            ["Трава"] = 5,
        },
    }

    function GB:EnsureStorage()
        nsDbc4 = nsDbc4 or {}
        nsDbc4.guildbank = nsDbc4.guildbank or {}

        local db = nsDbc4.guildbank
        db.guildBanks          = db.guildBanks          or {}
        db.guildBanksSettings  = db.guildBanksSettings  or {}
        db.gold                = db.gold                or {}
        db.balance             = db.balance             or {}
        db.guildBankTimestamps = db.guildBankTimestamps or {}
        db.guildBankVersions   = db.guildBankVersions   or {}
        return db
    end

    function GB:GetMySettings()
        local db = self:EnsureStorage()
        local myName = UnitName("player")
        db.guildBanksSettings[myName] = db.guildBanksSettings[myName] or {}
        return db.guildBanksSettings[myName]
    end

    function GB:IsGuildBankCharacter()
        local db = self:EnsureStorage()
        local myName = UnitName("player")
        local settings = db.guildBanksSettings[myName]
        if settings and settings.isGuildBank ~= nil then
            return settings.isGuildBank
        end
        local items = db.guildBanks[myName]
        return items and type(items) == "table" and #items > 0
    end

    function GB:SetGuildBankCharacter(enabled)
        local myName = UnitName("player")
        if enabled and not self.ALLOWED_NAMES[myName] then
            print("|cFFFF0000[NSQC4]|r Вы не можете стать гильдбанком — ваш ник не в списке разрешённых.")
            return false
        end

        local db = self:EnsureStorage()
        local settings = self:GetMySettings()
        settings.isGuildBank = enabled and true or false

        if enabled then
            db.guildBanks[myName] = db.guildBanks[myName] or {}
            if self.BuildLocalItemList then self:BuildLocalItemList() end
            if self.UpdateGoldInTable then self:UpdateGoldInTable() end
            SendAddonMessage(self.PREFIX.UPDATE, myName, "GUILD")
        else
            db.guildBanks[myName] = {}
            db.guildBankTimestamps[myName] = 0
            db.guildBankVersions[myName] = 0
            SendAddonMessage(self.PREFIX.REMOVE, myName, "GUILD")
        end

        if self.RefreshDisplay then self:RefreshDisplay() end
        return true
    end

    function GB:IsShowGuildBank()
        local settings = self:GetMySettings()
        return settings.showGuildBank and true or false
    end

    function GB:SetShowGuildBank(enabled)
        local settings = self:GetMySettings()
        settings.showGuildBank = enabled and true or false
    end

    function GB:ClearLocalTablesOnly()
        local db = self:EnsureStorage()
        local myName = UnitName("player")
        db.guildBanks[myName] = {}
        db.guildBankTimestamps[myName] = 0
        db.guildBankVersions[myName] = 0
        if self.RefreshDisplay then self:RefreshDisplay() end
    end

    function GB:GetItemSellPrice(itemLink)
        if not itemLink or string.find(itemLink, "|Hgold:") then return 0 end
        local _, _, itemIDStr = string.find(itemLink, "item:(%d+):")
        local itemID = itemIDStr and tonumber(itemIDStr)
        if not itemID then return 0 end

        local _, _, _, _, _, class, subclass, _, _, _, sellPrice = GetItemInfo(itemID)
        sellPrice = sellPrice or 0

        if class and self.PRICE_MULTIPLIERS.byClass[class] then
            local fixed = self.PRICE_MULTIPLIERS.byClass[class].fixedPrice
            if fixed then return fixed end
        end
        if subclass and self.PRICE_MULTIPLIERS.bySubclass[subclass] then
            return sellPrice * self.PRICE_MULTIPLIERS.bySubclass[subclass]
        end
        return sellPrice
    end

    GB:EnsureStorage()

end, 100)
