-- ============================================================================
-- NSQC4 / Quests / Field / Cells / Mouse
-- Одна логика: клики по клеткам 1..100 через единый регистратор мыши поля.
-- Любой клик внутри сетки (HitCell ~= nil) поглощается клеткой (return true)
-- и НЕ проваливается в бордюр.
--
-- При ЛКМ по клетке с центральным якорем (CENTER) — автоматически
-- разворачивает/сворачивает его (ToggleCellCenterExpanded).
--
-- API:
--   SetCellOnMouseClick(index, button, fn)  -- fn(button, index)
--   ClearCellMouse(index, button)
--
-- Отладка: /ns_cellclick on | off
-- ============================================================================

NSQC4.RegisterModule("quests", function()

    local QuestsField = NSQC4.QuestsFieldClass
    local CONST       = NSQC4.QuestsFieldConst
    local field       = NSQC4.Field
    if not QuestsField or not CONST or not field then return end

    local TOTAL = CONST.COLS * CONST.ROWS

    local CLICK_DEBUG = true
    local function dbg(...)
        if CLICK_DEBUG then print("|cff00ff00[CELL-CLICK]|r", ...) end
    end

    local function ShowCellPress(self, index)
        local tex = self._pressTex
        if not tex then return end
        local left, bottom, w, h = self:CellRect(index)
        if not left then return end
        tex:ClearAllPoints()
        tex:SetPoint("BOTTOMLEFT", self.frame, "BOTTOMLEFT", left, bottom)
        tex:SetSize(w, h)
        tex:Show()
    end

    local function HideCellPress(self)
        if self._pressTex then
            self._pressTex:Hide()
        end
    end

    function QuestsField:SetCellOnMouseClick(index, button, fn)
        index = tonumber(index) or 0
        if index < 1 or index > TOTAL or not button then return end

        self._cellClicks = self._cellClicks or {}
        self._cellClicks[index] = self._cellClicks[index] or {}
        self._cellClicks[index][button] = fn
    end

    function QuestsField:ClearCellMouse(index, button)
        index = tonumber(index) or 0
        if not self._cellClicks or not self._cellClicks[index] then return end

        if button then
            self._cellClicks[index][button] = nil
        else
            self._cellClicks[index] = nil
        end
    end

    if type(field.AddMouseHandler) == "function" then
        field:AddMouseHandler(function(x, y, button, event)
            if event == "up" then
                HideCellPress(field)
                return false
            end

            if event ~= "down" then return false end

            local index = field:HitCell(x, y)
            if not index then return false end

            dbg(string.format("клетка=%d button=%s (x=%.1f, y=%.1f)", index, tostring(button), x, y))

            if button == "LeftButton" then
                ShowCellPress(field, index)

                if field.HasCellCenterAnchor and field:HasCellCenterAnchor(index) then
                    field:ToggleCellCenterExpanded(index)
                    dbg("CENTER expanded ->", tostring(field:IsCellCenterExpanded(index)))
                end
            end

            local handlers = field._cellClicks and field._cellClicks[index]
            local fn = handlers and handlers[button]
            if fn then
                dbg("вызываю триггер клетки:", index, button)
                fn(button, index)
            end

            -- Любой клик внутри сетки поглощается клеткой и не уходит в бордюр
            return true
        end)
    end

    SLASH_NSCELLCLICK1 = "/ns_cellclick"
    SlashCmdList["NSCELLCLICK"] = function(msg)
        local cmd = (msg or ""):lower():match("^(%S*)")
        if cmd == "on" then
            CLICK_DEBUG = true
            print("[CELL-CLICK] DEBUG = true")
        elseif cmd == "off" then
            CLICK_DEBUG = false
            print("[CELL-CLICK] DEBUG = false")
        else
            print("[CELL-CLICK] /ns_cellclick on | off")
        end
    end

end, 394)
