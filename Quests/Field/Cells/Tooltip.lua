-- ============================================================================
-- NSQC4 / Quests / Field / Cells / Tooltip
-- Одна логика: API тултипов клеток 1..100 без создания лишних фреймов.
--
-- API:
--   SetCellTooltip(index, tooltipFn)  -- tooltipFn(field, index) пишет AddLine
--   ClearCellTooltip(index)
--   HasCellTooltip(index) → boolean
--   RefreshCellTooltip(index)
--   ClearAllCellTooltips()
--
-- Внутренние методы (для Cells/Hover.lua):
--   ShowCellTooltip(index)
--   HideCellTooltip()
-- ============================================================================

NSQC4.RegisterModule("quests", function()

    local QuestsField = NSQC4.QuestsFieldClass
    local CONST       = NSQC4.QuestsFieldConst
    if not QuestsField or not CONST then return end

    local TOTAL = CONST.COLS * CONST.ROWS

    local function ValidIndex(index)
        index = tonumber(index) or 0
        if index < 1 or index > TOTAL then return nil end
        return index
    end

    -- ========================================================================
    -- Показать тултип для клетки index (привязка к правому верхнему углу клетки)
    -- ========================================================================
    function QuestsField:ShowCellTooltip(index)
        index = ValidIndex(index)
        if not index or not self.frame then return false end

        local fn = self._cellTooltips and self._cellTooltips[index]
        if not fn then
            self:HideCellTooltip()
            return false
        end

        local left, bottom, w, h = self:CellRect(index)
        if not left then return false end

        local fh = self.frame:GetHeight() or 0
        local offsetX = left + w
        local offsetY = (bottom + h) - fh

        GameTooltip:SetOwner(self.frame, "ANCHOR_NONE")
        GameTooltip:ClearAllPoints()
        GameTooltip:SetPoint("BOTTOMLEFT", self.frame, "TOPLEFT", offsetX + 4, offsetY)
        GameTooltip:ClearLines()

        local ok, err = pcall(fn, self, index)
        if not ok then
            print("|cffff0000[NSQC4]|r CellTooltip error:", tostring(err))
            GameTooltip:Hide()
            return false
        end

        self._tooltipCell = index
        GameTooltip:Show()
        return true
    end

    -- ========================================================================
    -- Скрыть тултип клетки
    -- ========================================================================
    function QuestsField:HideCellTooltip()
        if self._tooltipCell then
            self._tooltipCell = nil
            GameTooltip:Hide()
        end
    end

    -- ========================================================================
    -- Публичный API для игры
    -- ========================================================================
    function QuestsField:SetCellTooltip(index, tooltipFn)
        index = ValidIndex(index)
        if not index then return false end

        self._cellTooltips = self._cellTooltips or {}

        if type(tooltipFn) == "function" then
            self._cellTooltips[index] = tooltipFn
            if self._hoveredCell == index then
                self:ShowCellTooltip(index)
            end
        else
            self._cellTooltips[index] = nil
            if self._tooltipCell == index then
                self:HideCellTooltip()
            end
        end

        return true
    end

    function QuestsField:ClearCellTooltip(index)
        return self:SetCellTooltip(index, nil)
    end

    function QuestsField:HasCellTooltip(index)
        index = ValidIndex(index)
        if not index then return false end
        return (self._cellTooltips and self._cellTooltips[index]) ~= nil
    end

    function QuestsField:RefreshCellTooltip(index)
        index = ValidIndex(index or self._hoveredCell)
        if not index then return false end
        if self._hoveredCell == index then
            return self:ShowCellTooltip(index)
        end
        return false
    end

    function QuestsField:ClearAllCellTooltips()
        self._cellTooltips = {}
        self:HideCellTooltip()
    end

end, 397)
