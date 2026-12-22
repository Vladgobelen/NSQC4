-- ============================================================================
-- NSQC4 / Quests / Field / Cells / Render / Text
-- Одна логика: текст по центру клетки (режим "always" или "hover")
-- на _overlayLayer (OVERLAY), без создания лишних фреймов.
--
-- ВАЖНО: вес 398 > 390 (Frame/Mouse/Register.lua), иначе AddMouseHandler
-- ещё не создан и режим "hover" не подпишется на движение мыши.
--
-- API для игры:
--   SetCellText(index, text, mode, opts)
--     index — номер клетки (1..100)
--     text  — строка | число | nil (nil/"" → очистить)
--     mode  — "always" (по умолчанию) | "hover"
--     opts  — { r, g, b, size } | nil
--   ClearCellText(index)
--   ClearAllCellTexts()
--   ReflowCellTexts()
--
-- Отладка: /ns_celltext on | off | dump
-- ============================================================================

NSQC4.RegisterModule("quests", function()

    local QuestsField = NSQC4.QuestsFieldClass
    local CONST       = NSQC4.QuestsFieldConst
    local field       = NSQC4.Field
    if not QuestsField or not CONST or not field then return end

    local TOTAL        = CONST.COLS * CONST.ROWS
    local DEFAULT_FONT = "Fonts\\FRIZQT__.TTF"
    local DEFAULT_SIZE = 11

    local TEXT_DEBUG = true
    local function dbg(...)
        if TEXT_DEBUG then print("|cff66ccff[CELL-TEXT]|r", ...) end
    end

    local function EnsureFontString(self, index)
        local layer = self._overlayLayer or self.frame
        if not layer then return nil end

        local c = self:GetCellRenderCache(index)
        if not c then return nil end

        if not c.textFs then
            local fs = layer:CreateFontString(nil, "OVERLAY")
            fs:SetFont(DEFAULT_FONT, DEFAULT_SIZE, "OUTLINE")
            fs:SetJustifyH("CENTER")
            fs:SetJustifyV("MIDDLE")
            fs:Hide()
            c.textFs = fs
        end
        return c.textFs
    end

    local function PositionFontString(self, index, fs)
        local left, bottom, w, h = self:CellRect(index)
        if not left then return false end

        fs:ClearAllPoints()
        fs:SetWidth(math.max(1, w - 2))
        fs:SetPoint("CENTER", self.frame, "BOTTOMLEFT", left + w / 2, bottom + h / 2)
        return true
    end

    local function ShouldShowText(self, index, def)
        if not def or not def.text or def.text == "" then
            return false
        end
        if def.mode == "hover" then
            return self._hoveredCell == index
        end
        return true
    end

    local function ApplyTextVisual(self, index)
        local c = self:GetCellRenderCache(index)
        if not c then return false end

        local def = c.spec and c.spec.text
        local fs  = c.textFs

        if not def or not def.text or def.text == "" then
            if fs then
                fs:SetText("")
                fs:Hide()
            end
            return true
        end

        fs = EnsureFontString(self, index)
        if not fs then return false end

        if not PositionFontString(self, index, fs) then
            fs:Hide()
            return false
        end

        local size = tonumber(def.size) or DEFAULT_SIZE
        fs:SetFont(DEFAULT_FONT, size, "OUTLINE")
        fs:SetTextColor(def.r or 1, def.g or 1, def.b or 1, 1)
        fs:SetText(def.text)

        if ShouldShowText(self, index, def) then
            fs:Show()
        else
            fs:Hide()
        end

        return true
    end

    -- ========================================================================
    -- Публичный API
    -- ========================================================================
    function QuestsField:SetCellText(index, text, mode, opts)
        local c = self:GetCellRenderCache(index)
        if not c then return false end

        local str = (text ~= nil) and tostring(text) or ""
        if str == "" then
            c.spec.text = nil
            dbg("очищен текст клетки:", index)
            return ApplyTextVisual(self, index)
        end

        opts = opts or {}
        local cleanMode = (mode == "hover") and "hover" or "always"

        c.spec.text = {
            text = str,
            mode = cleanMode,
            r    = opts.r,
            g    = opts.g,
            b    = opts.b,
            size = opts.size,
        }

        dbg(string.format("клетка=%d text='%s' mode=%s hovered=%s",
            index, str, cleanMode, tostring(self._hoveredCell)))
        return ApplyTextVisual(self, index)
    end

    function QuestsField:ClearCellText(index)
        return self:SetCellText(index, nil)
    end

    function QuestsField:ClearAllCellTexts()
        if not self._cellRender then return end
        for index, c in pairs(self._cellRender) do
            if c.spec and c.spec.text then
                c.spec.text = nil
                ApplyTextVisual(self, index)
            end
        end
    end

    function QuestsField:ReflowCellTexts()
        if not self._cellRender then return end
        for index, c in pairs(self._cellRender) do
            if c.textFs and c.spec and c.spec.text then
                PositionFontString(self, index, c.textFs)
            end
        end
    end

    -- ========================================================================
    -- Синхронизация режима "hover" через единую шину мыши
    -- ========================================================================
    local lastTextHoverCell = nil

    local function UpdateHoverText(newCell)
        if newCell == lastTextHoverCell then return end

        local oldCell = lastTextHoverCell
        lastTextHoverCell = newCell

        if oldCell then
            local cOld = field:GetCellRenderCache(oldCell)
            if cOld and cOld.spec and cOld.spec.text and cOld.spec.text.mode == "hover" then
                if cOld.textFs then
                    cOld.textFs:Hide()
                    dbg("hover hide cell:", oldCell)
                end
            end
        end

        if newCell then
            local cNew = field:GetCellRenderCache(newCell)
            if cNew and cNew.spec and cNew.spec.text and cNew.spec.text.mode == "hover" then
                if cNew.textFs then
                    cNew.textFs:Show()
                    dbg("hover show cell:", newCell, "text:", cNew.spec.text.text)
                end
            end
        end
    end

    if type(field.AddMouseHandler) == "function" then
        field:AddMouseHandler(function(x, y, button, event)
            if event == "leave" then
                UpdateHoverText(nil)
                return false
            end

            if event == "move" then
                local index = field:HitCell(x, y)
                UpdateHoverText(index)
                return false
            end

            return false
        end)
        dbg("Подписка на мышь для режима hover зарегистрирована (вес 398)")
    else
        print("|cffff0000[CELL-TEXT]|r ОШИБКА: field:AddMouseHandler == nil")
    end

    -- ========================================================================
    -- Слэш-команда отладки
    -- ========================================================================
    SLASH_NSCELLTEXT1 = "/ns_celltext"
    SlashCmdList["NSCELLTEXT"] = function(msg)
        local cmd = (msg or ""):lower():match("^(%S*)")
        if cmd == "on" then
            TEXT_DEBUG = true
            print("[CELL-TEXT] DEBUG = true")
        elseif cmd == "off" then
            TEXT_DEBUG = false
            print("[CELL-TEXT] DEBUG = false")
        elseif cmd == "dump" then
            local n = 0
            if field._cellRender then
                for idx, c in pairs(field._cellRender) do
                    if c.spec and c.spec.text then
                        n = n + 1
                        print(string.format("[CELL-TEXT] cell=%d text='%s' mode=%s shown=%s",
                            idx, c.spec.text.text, c.spec.text.mode,
                            tostring(c.textFs and c.textFs:IsShown())))
                    end
                end
            end
            print("[CELL-TEXT] всего текстов:", n)
        else
            print("[CELL-TEXT] /ns_celltext on | off | dump")
        end
    end

end, 398)
