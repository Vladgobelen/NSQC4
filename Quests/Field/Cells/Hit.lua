-- ============================================================================
-- NSQC4 / Quests / Field / Cells / Hit
-- Одна логика: геометрия клеток 1..100 (CellRect, HitCell).
--
--   CellRect(index) → left, bottom, w, h | nil
--   HitCell(x, y)   → index (1..100) | nil
--     x, y — координаты курсора в системе frame (BOTTOMLEFT = 0,0)
-- ============================================================================

NSQC4.RegisterModule("quests", function()

    local QuestsField = NSQC4.QuestsFieldClass
    local CONST       = NSQC4.QuestsFieldConst
    if not QuestsField or not CONST then return end

    local COLS         = CONST.COLS
    local ROWS         = CONST.ROWS
    local TOTAL        = COLS * ROWS
    local CELL_GAP     = CONST.CELL_GAP
    local GRID_PADDING = CONST.GRID_PADDING

    -- ========================================================================
    -- CellRect(index) → left, bottom, cellW, cellH | nil
    -- ========================================================================
    function QuestsField:CellRect(index)
        local f = self.frame
        if not f then return nil end

        index = tonumber(index) or 0
        if index < 1 or index > TOTAL then return nil end

        local fw, fh = f:GetWidth(), f:GetHeight()
        if not fw or not fh or fw <= 0 or fh <= 0 then return nil end

        local cellW = (fw - GRID_PADDING * 2 - (COLS - 1) * CELL_GAP) / COLS
        local cellH = (fh - GRID_PADDING * 2 - (ROWS - 1) * CELL_GAP) / ROWS
        if cellW <= 0 or cellH <= 0 then return nil end

        local i   = index - 1
        local col = i % COLS
        local row = math.floor(i / COLS)

        local left   = GRID_PADDING + col * (cellW + CELL_GAP)
        local bottom = GRID_PADDING + row * (cellH + CELL_GAP)
        return left, bottom, cellW, cellH
    end

    -- ========================================================================
    -- HitCell(x, y) → index (1..100) | nil
    -- ========================================================================
    function QuestsField:HitCell(x, y)
        if not x or not y then return nil end
        local f = self.frame
        if not f then return nil end

        local fw, fh = f:GetWidth(), f:GetHeight()
        if not fw or not fh or fw <= 0 or fh <= 0 then return nil end

        local cellW = (fw - GRID_PADDING * 2 - (COLS - 1) * CELL_GAP) / COLS
        local cellH = (fh - GRID_PADDING * 2 - (ROWS - 1) * CELL_GAP) / ROWS
        if cellW <= 0 or cellH <= 0 then return nil end

        local gx = x - GRID_PADDING
        local gy = y - GRID_PADDING
        local gridW = fw - GRID_PADDING * 2
        local gridH = fh - GRID_PADDING * 2

        if gx < 0 or gx >= gridW or gy < 0 or gy >= gridH then
            return nil
        end

        local stepX = cellW + CELL_GAP
        local stepY = cellH + CELL_GAP

        local col = math.floor(gx / stepX)
        local row = math.floor(gy / stepY)

        if col < 0 or col >= COLS or row < 0 or row >= ROWS then
            return nil
        end

        -- Если между клетками есть зазор CELL_GAP > 0 — проверяем попадание
        if CELL_GAP > 0 then
            if (gx - col * stepX) >= cellW or (gy - row * stepY) >= cellH then
                return nil
            end
        end

        return row * COLS + col + 1
    end

end, 335)
