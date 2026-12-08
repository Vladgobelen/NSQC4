-- ============================================================================
-- NSQC4 / Guild / KickInactive
-- ============================================================================

NSQC4.RegisterModule("kick", function()

    local KICK_REQUIRED_DAYS = {
        [29] = 3, [39] = 3, [49] = 4, [59] = 5,
        [69] = 6, [79] = 7, [999] = 14,
    }

    local KICK_ALLOWED_RANKS = {
        ["и.о. констебля"] = true,
        ["мл. констебль"]  = true,
    }

    -- ========================================================================
    local function ShouldKick(rankName, level, publicNote, officerNote, days)
        rankName    = rankName    or ""
        publicNote  = publicNote  or ""
        officerNote = officerNote or ""

        if not KICK_ALLOWED_RANKS[rankName:lower()] then
            return false
        end
        if publicNote ~= "" then
            return false
        end

        if officerNote ~= "" then
            local of1, of3 = string.match(officerNote, "^%s*(%S+)%s+%S+%s+(%S+)%s*$")
            if not (of1 and of3 and tonumber(of1) == 0 and tonumber(of3) == 0) then
                return false
            end
        end

        local lvl = tonumber(level)
        if not lvl then return false end

        local required
        for maxLvl, daysReq in pairs(KICK_REQUIRED_DAYS) do
            if lvl <= maxLvl then required = daysReq; break end
        end
        if not required then return false end
        if days < required then
            return false
        end

        return true
    end

    -- ========================================================================
    local function PlayerExistsInGuild(nick)
        local target = (nick or ""):lower()
        for i = 1, GetNumGuildMembers() do
            local name = GetGuildRosterInfo(i)
            if name and name:lower() == target then
                return true
            end
            if name and name:lower():match("^" .. target .. "%-") then
                return true
            end
        end
        return false
    end

    -- ========================================================================
    local function CollectCandidates()
        local list, total = {}, GetNumGuildMembers()
        for i = 1, total do
            local name, rankName, _, level, _, _, publicNote, officerNote = GetGuildRosterInfo(i)
            if name and rankName and level then
                local y, m, d = GetGuildRosterLastOnline(i)
                local days = (y or 0) * 365 + (m or 0) * 30 + (d or 0)
                if ShouldKick(rankName, level, publicNote, officerNote, days) then
                    table.insert(list, {
                        name = name, rank = rankName, level = level, days = days,
                        publicNote = publicNote or "", officerNote = officerNote or "",
                    })
                end
            end
        end
        return list
    end

    -- ========================================================================
    local function StartKickSequence(candidates)
        local idx = 1
        local frame = CreateFrame("Frame")
        frame.elapsed = 0
        frame:SetScript("OnUpdate", function(self, dt)
            self.elapsed = self.elapsed + dt
            if self.elapsed < 0.1 then return end
            self.elapsed = 0

            local c = candidates[idx]
            if not c then
                self:SetScript("OnUpdate", nil)
                return
            end

            GuildUninvite(c.name)
            SendChatMessage(string.format(
                "[gKick] %s (%s, ур.%s, %s дн) Пуб:'%s' Оф:'%s' - КИКНУТ",
                c.name, c.rank, c.level, c.days, c.publicNote, c.officerNote
            ), "OFFICER")

            idx = idx + 1
        end)
    end

    -- ========================================================================
    function NSQC4.RunGuildKick(words, sender, text, channel, prefix)
        if sender ~= UnitName("player") then
            return
        end
        if not IsInGuild() then
            return
        end

        local targetNick = words and words[2]
        if targetNick and targetNick ~= "" then
            targetNick = targetNick:match("^([^%-]+)") or targetNick
        end

        -- === РЕЖИМ 1 ===
        if targetNick and targetNick ~= "" then
            if not PlayerExistsInGuild(targetNick) then
                print("|cffff8080[NSQC4]|r Игрок " .. targetNick .. " не найден в гильдии.")
                return
            end
            GuildUninvite(targetNick)
            SendChatMessage(string.format("[gKick] %s — КИКНУТ (вручную)", targetNick), "OFFICER")
            return
        end

        -- === РЕЖИМ 2 ===
        local memberCount = GetNumGuildMembers()
        if memberCount == 0 then
            GuildRoster()
            local f = CreateFrame("Frame")
            f:RegisterEvent("GUILD_ROSTER_UPDATE")
            f:SetScript("OnEvent", function(self, _, isFullUpdate)
                self:UnregisterEvent("GUILD_ROSTER_UPDATE")
                if isFullUpdate then
                    local list = CollectCandidates()
                    if #list > 0 then
                        StartKickSequence(list)
                    else
                        print("|cff00ff00[NSQC4]|r Нет кандидатов на кик.")
                    end
                end
            end)
            return
        end

        local list = CollectCandidates()
        if #list > 0 then
            StartKickSequence(list)
        else
            print("|cff00ff00[NSQC4]|r Нет кандидатов на кик.")
        end
    end

    -- ========================================================================
    NSQC4.ChatHandler:Register("GUILD:-кик", {
        func = function(words, sender, text, channel, prefix)
            return NSQC4.RunGuildKick(words, sender, text, channel, prefix)
        end,
        stopOnMatch = true,
    })

    NSQC4.SetModuleMeta("kick", {
        label   = "Кик неактивных",
        tooltip = "Команда «-кик [Ник]» в гильд-чате. Без ника — массовый кик неактивных по критериям (звание, заметки, офлайн).",
        order   = 100,
    })

end)