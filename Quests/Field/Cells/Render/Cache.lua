-- ============================================================================
-- NSQC4 / Quests / Field / Cells / Render / Cache
-- Одна логика: кэш текстур слоёв клетки 1..100 на общем frame (без 100 фреймов).
--
--   GetCellRenderCache(index) → table | nil
--   GetCellRenderSpec(index)  → table | nil
--   ClearCellRenderCache(index)
-- ============================================================================

NSQC4.RegisterModule("quests", function()

    local QuestsField = NSQC4.QuestsFieldClass
    local CONST       = NSQC4.QuestsFieldConst
    if not QuestsField or not CONST then return end

    local TOTAL = CONST.COLS * CONST.ROWS

    function QuestsField:GetCellRenderCache(index)
        index = tonumber(index) or 0
        if index < 1 or index > TOTAL then return nil end

        self._cellRender = self._cellRender or {}
        if not self._cellRender[index] then
            self._cellRender[index] = {
                spec = {},
            }
        end
        return self._cellRender[index]
    end

    function QuestsField:GetCellRenderSpec(index)
        local c = self:GetCellRenderCache(index)
        return c and c.spec or nil
    end

end, 345)
