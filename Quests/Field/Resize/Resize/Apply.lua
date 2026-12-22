-- ============================================================================
-- NSQC4 / Quests / Field / Resize / Resize / Apply
-- Одна логика: перерисовка всех элементов под новый размер.
-- ============================================================================

NSQC4.RegisterModule("quests", function()

    local QuestsField = NSQC4.QuestsFieldClass
    if not QuestsField then return end

    function QuestsField:ApplyNewSize()
        -- 1. Сетка
        if self.ReflowCells then self:ReflowCells() end

        -- 2. Содержимое клеток
        if self.ReflowCellTerrain then self:ReflowCellTerrain() end
        if self.ReflowCellBuild   then self:ReflowCellBuild()   end
        if self.ReflowCellAnchors then self:ReflowCellAnchors() end
        if self.ReflowCellTexts   then self:ReflowCellTexts()   end
        if self.RefreshCellHover  then self:RefreshCellHover()  end

        -- 3. Кнопки панелей
        if self.RefreshAllButtons then self:RefreshAllButtons() end

        -- 4. Свитчеры
        if self.RefreshSwitchers then self:RefreshSwitchers() end
    end

end, 402)
