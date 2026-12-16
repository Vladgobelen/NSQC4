-- ============================================================================
-- NSQC4 / Guild / LvlUpSound
-- Ловит аддон-сообщение с префиксом "ns_lvlup" в гильд-чате и,
-- если в теле указан ник текущего игрока, проигрывает звук lvlUp.ogg.
-- ============================================================================

NSQC4.RegisterModule("lvlup_sound", function()

    local SOUND_PATH = "Interface\\AddOns\\NSQC4\\Media\\Sounds\\lvlUp.ogg"

    local function ShortName(nick)
        if not nick or nick == "" then return "" end
        return nick:match("^([^%-]+)") or nick
    end

    local f = CreateFrame("Frame")
    f:RegisterEvent("CHAT_MSG_ADDON")
    f:SetScript("OnEvent", function(_, _, prefix, message, channel)
        if prefix ~= "ns_lvlup" or channel ~= "GUILD" then return end

        local targetNick = message and message:match("^%s*(.-)%s*$")
        if not targetNick or targetNick == "" then return end

        local me = UnitName("player")
        if ShortName(targetNick):lower() == ShortName(me):lower() then
            PlaySoundFile(SOUND_PATH)
        end
    end)

    NSQC4.SetModuleMeta("lvlup_sound", {
        label   = "Звук повышения уровня",
        tooltip = "Проигрывает звуковой сигнал при получении нового гильдейского уровня.",
        order   = 85,
    })

end)
