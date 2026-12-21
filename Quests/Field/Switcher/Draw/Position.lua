-- ============================================================================
-- NSQC4 / Quests / Field / Switcher / Draw / Position
-- Одна логика: установка позиции и размера свитчера.
-- ============================================================================

NSQC4.RegisterModule("quests", function()

    local QuestsField = NSQC4.QuestsFieldClass
    local CONST       = NSQC4.QuestsFieldConst
    if not QuestsField or not CONST then return end

    local FIRST_CELL = CONST.PANEL_FIRST_CELL

    function QuestsField:PositionSwitcher(rec)
        local f = self.frame
        if not f or not FIRST_CELL then return false end

        local cx, cy = self:PanelButtonXY(rec.side, FIRST_CELL[rec.side])
        if not cx then return false end

        rec.texture:ClearAllPoints()
        rec.texture:SetPoint("CENTER", f, "BOTTOMLEFT", cx, cy)

        if not self:IsPressed(rec.texture) then
            local bs = self:GetButtonSize()
            rec.texture:SetSize(bs, bs)
        end

        return true
    end

end, 612)
