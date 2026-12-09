-- ============================================================================
-- NSQC4 / Interface / Mail
-- Модуль "ui_mail": кнопка на вкладке "Отправить" + перехват "Отправить".
-- ОТЛАДКА: NSQC4.MAIL_DEBUG = true
--
-- Появление кнопки: OnShow у SendMailNameEditBox
-- Скрытие кнопки:   OnHide у SendMailNameEditBox
-- Хук "Отправить":  SetScript с сохранением оригинала + guard
-- Запись в историю: только после MAIL_SEND_SUCCESS
-- ============================================================================

NSQC4 = NSQC4 or {}
NSQC4.MAIL_DEBUG = false   -- ← выключить после проверки

local function DBG(...)
    if NSQC4.MAIL_DEBUG then
        print("|cff00ff00[NSQC4/mail]|r", ...)
    end
end

NSQC4.RegisterModule("ui_mail", function()

    DBG("init ui_mail: Mail.lua start")

    local mailButton
    local pending = nil

    -- ========================================================================
    -- Поиск фреймов
    -- ========================================================================
    local function GetSendMailFrame()
        if SendMailFrame then return SendMailFrame end
        if MailFrame and MailFrame.SendMailFrame then return MailFrame.SendMailFrame end
        if MailFrame and MailFrame.sendMailFrame then return MailFrame.sendMailFrame end
        return nil
    end

    local function GetNameEditBox()
        if SendMailNameEditBox then return SendMailNameEditBox end
        if MailFrame and MailFrame.SendMailNameEditBox then return MailFrame.SendMailNameEditBox end
        return nil
    end

    local function GetSendButton()
        if SendMailMailButton then return SendMailMailButton end
        if MailFrame and MailFrame.SendMailMailButton then return MailFrame.SendMailMailButton end
        return nil
    end

    -- ========================================================================
    -- Кнопка "История"
    -- ========================================================================
    local function CreateMailButton()
        local smf = GetSendMailFrame()
        DBG("CreateMailButton: SendMailFrame =", tostring(smf))
        if not smf then
            DBG("  → SendMailFrame не найден, выходим")
            return
        end
        if mailButton then
            mailButton:Show()
            return
        end

        local btn = CreateFrame("Button", "NSQC4MailHistoryBtn", smf, "UIPanelButtonTemplate")
        btn:SetSize(80, 22)
        btn:SetPoint("BOTTOMLEFT", smf, "TOPLEFT", 0, 4)
        btn:SetText("История")
        btn:SetScript("OnClick", function()
            DBG("клик по кнопке 'История'")
            NSQC4.MailHistoryFrame.Show()
        end)
        mailButton = btn
        DBG("  → кнопка создана и показана")
    end

    local function HideMailButton()
        if mailButton then
            DBG("HideMailButton: скрываю кнопку")
            mailButton:Hide()
        end
    end

    -- ========================================================================
    -- Снимок полей ДО отправки. Запись — только по MAIL_SEND_SUCCESS.
    -- ========================================================================
    local function CapturePending()
        local to      = SendMailNameEditBox    and SendMailNameEditBox:GetText()    or ""
        local subject = SendMailSubjectEditBox and SendMailSubjectEditBox:GetText() or ""
        local body    = SendMailBodyEditBox    and SendMailBodyEditBox:GetText()    or ""
        DBG("CapturePending: to =", tostring(to), "subject =", tostring(subject), "bodyLen =", #tostring(body))

        local attachments = {}
        for i = 1, 12 do
            local itemName, _, itemCount = GetSendMailItem(i)
            local itemLink = GetSendMailItemLink and GetSendMailItemLink(i) or nil
            if itemName then
                DBG("  attach["..i.."] =", tostring(itemName), "x", tostring(itemCount))
                table.insert(attachments, {
                    name  = itemName,
                    count = itemCount or 1,
                    link  = itemLink,
                })
            end
        end

        pending = {
            to          = to,
            subject     = subject,
            body        = body,
            attachments = attachments,
            money       = GetSendMailMoney and GetSendMailMoney() or 0,
            cod         = GetSendMailCOD   and GetSendMailCOD()   or 0,
            t           = GetTime(),
        }
    end

    -- ========================================================================
    -- Перехватчик "Отправить"
    -- ========================================================================
    NSQC4.MailSendInterceptor = function(self, ...)
        DBG("SendMail onClick intercepted")
        CapturePending()
        local orig = self._nsqc4OrigOnClick
        if orig then
            orig(self, ...)
        elseif SendMailMailButton_OnClick then
            SendMailMailButton_OnClick(self, ...)
        else
            DBG("  → |cffff0000ОРИГИНАЛ НЕ НАЙДЕН|r")
        end
    end

    -- ========================================================================
    -- Установка хука на "Отправить"
    -- ========================================================================
    local function InstallSendHook(btn)
        if not btn then return end
        if btn:GetScript("OnClick") == NSQC4.MailSendInterceptor then
            DBG("  → наш обработчик уже стоит")
            return
        end
        local orig = btn:GetScript("OnClick")
        btn._nsqc4OrigOnClick = orig
        btn:SetScript("OnClick", NSQC4.MailSendInterceptor)
        DBG("  → SetScript установлен, orig =", tostring(orig))
    end

    -- ========================================================================
    -- Guard: восстановить наш OnClick, если кто-то перетёр
    -- ========================================================================
    local guard = CreateFrame("Frame")
    guard.elapsed = 0
    guard:SetScript("OnUpdate", function(self, dt)
        self.elapsed = self.elapsed + dt
        if self.elapsed < 1.0 then return end
        self.elapsed = 0

        local eb = GetNameEditBox()
        if not eb or not eb:IsShown() then return end

        local btn = GetSendButton()
        if not btn then return end

        if btn:GetScript("OnClick") ~= NSQC4.MailSendInterceptor then
            DBG("guard: SetScript перетёрт кем-то, восстанавливаем")
            InstallSendHook(btn)
        end
    end)

    -- ========================================================================
    -- Запись только при успешной отправке
    -- ========================================================================
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("MAIL_SEND_SUCCESS")
    ev:SetScript("OnEvent", function()
        if pending and pending.to ~= "" then
            DBG("MAIL_SEND_SUCCESS → сохраняем в историю")
            NSQC4.MailStorage.Add(pending)
        else
            DBG("MAIL_SEND_SUCCESS, но pending пуст")
        end
        pending = nil
    end)

    -- Таймаут: если за 5 сек подтверждения нет — сбрасываем pending
    local timeout = CreateFrame("Frame")
    timeout.elapsed = 0
    timeout:SetScript("OnUpdate", function(self, dt)
        if not pending then self.elapsed = 0; return end
        self.elapsed = self.elapsed + dt
        if self.elapsed >= 5 then
            DBG("pending timeout (5 сек) — сбрасываем, записи не будет")
            pending = nil
            self.elapsed = 0
        end
    end)

    -- ========================================================================
    -- Триггеры на SendMailNameEditBox
    -- ========================================================================
    local function AttachTriggers()
        local eb = GetNameEditBox()
        DBG("AttachTriggers: SendMailNameEditBox =", tostring(eb))
        if not eb then return false end
        if eb._nsqc4TriggersAttached then return true end
        eb._nsqc4TriggersAttached = true

        eb:HookScript("OnShow", function()
            DBG("SendMailNameEditBox:OnShow → показываем кнопку")
            CreateMailButton()
            InstallSendHook(GetSendButton())
        end)

        eb:HookScript("OnHide", function()
            DBG("SendMailNameEditBox:OnHide → скрываем кнопку")
            HideMailButton()
        end)

        DBG("  → триггеры OnShow/OnHide установлены")

        if eb:IsShown() then
            DBG("  → SendMailNameEditBox уже показан, создаём кнопку сейчас")
            CreateMailButton()
            InstallSendHook(GetSendButton())
        end
        return true
    end

    -- ========================================================================
    -- Ожидание появления SendMailNameEditBox
    -- ========================================================================
    local waiter = CreateFrame("Frame")
    waiter.elapsed = 0
    waiter.tries = 0
    waiter:SetScript("OnUpdate", function(self, dt)
        self.elapsed = self.elapsed + dt
        self.tries = self.tries + 1

        if AttachTriggers() then
            DBG("AttachTriggers успешно через", string.format("%.2f", self.elapsed), "сек")
            self:SetScript("OnUpdate", nil)
            return
        end

        if self.elapsed >= 10 then
            self:SetScript("OnUpdate", nil)
            DBG("|cffff0000SendMailNameEditBox не найден за 10 сек!|r")
        elseif self.tries % 60 == 0 then
            DBG("всё ещё ищем SendMailNameEditBox...", string.format("%.1f", self.elapsed), "сек")
        end
    end)

    -- ========================================================================
    -- Слэш-команда
    -- ========================================================================
    SLASH_NS_MAILHISTORY1 = "/ns_mailhistory"
    SlashCmdList["NS_MAILHISTORY"] = function()
        DBG("slash /ns_mailhistory")
        NSQC4.MailHistoryFrame.Show()
    end

    -- ========================================================================
    -- Кнопка на SlashPanel
    -- ========================================================================
    if NSQC4.SlashPanel_RegisterButton then
        NSQC4.SlashPanel_RegisterButton(
            "M",
            "/ns_mailhistory",
            "Открыть историю отправленных писем",
            function()
                SlashCmdList["NS_MAILHISTORY"]("")
            end
        )
        DBG("кнопка 'M' зарегистрирована на панели")
    else
        DBG("|cffff0000NSQC4.SlashPanel_RegisterButton ОТСУТСТВУЕТ|r")
    end

    -- ========================================================================
    -- Метаданные
    -- ========================================================================
    NSQC4.SetModuleMeta("ui_mail", {
        label   = "Почта",
        tooltip = "История отправленных писем. Кнопка на вкладке 'Отправить' и команда /ns_mailhistory.",
        order   = 200,
    })

    DBG("init ui_mail: Mail.lua done")

end, 220)