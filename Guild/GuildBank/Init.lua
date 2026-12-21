-- ============================================================================
-- NSQC4 / GuildBank / Init
-- Точка входа: слэш-команды, кнопка на SlashPanel, метаданные и старт при входе
-- ============================================================================

NSQC4.RegisterModule("guildbank", function()

    local GB = NSQC4.GuildBank

    -- Слэш-команды
    SLASH_NSAUKGB1 = "/nsagb"
    SLASH_NSAUKGB2 = "/nsaguildbank"
    SlashCmdList["NSAUKGB"] = function()
        GB:Toggle()
    end

    -- Кнопка на слэш-панели у миникарты
    if NSQC4.SlashPanel_RegisterButton then
        NSQC4.SlashPanel_RegisterButton(
            "ГБ",
            "/nsagb",
            'Гильдбанк "Ночной Стражи"',
            function()
                GB:Toggle()
            end
        )
    end

    -- При входе в игру: если персонаж отмечен как гильдбанк в nsDbc4, сразу обновляем его инвентарь и золото
    local loginFrame = CreateFrame("Frame")
    loginFrame:RegisterEvent("PLAYER_LOGIN")
    loginFrame:SetScript("OnEvent", function(self)
        self:UnregisterEvent("PLAYER_LOGIN")
        GB:EnsureStorage()
        if GB:IsGuildBankCharacter() then
            GB:BuildLocalItemList()
            GB:UpdateGoldInTable()
        end
    end)

    -- Метаданные модуля для окна настроек NSQC4
    NSQC4.SetModuleMeta("guildbank", {
        label   = "Гильдбанк",
        tooltip = 'Просмотр и синхронизация гильдбанка "Ночной Стражи". Команда: /nsagb.',
        order   = 70,
    })

end, 125)
