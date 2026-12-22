-- ============================================================================
-- NSQC4 / Quests / Field / UI / ContextMenu
-- Одна логика: контекстное меню поля (один общий фрейм UIDropDownMenuTemplate).
--
-- API для игры:
--   ShowContextMenu(menuItems, index)
--     menuItems = { { text = "Пункт", func = function(index) ... end }, ... }
--   SetCellContextMenu(index, menuItems)   -- привязать меню к ПКМ по клетке
--   ClearCellContextMenu(index)
--   CloseContextMenu()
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

    local function EnsureMenuFrame(self)
        if self._contextMenuFrame then
            return self._contextMenuFrame
        end

        local f = CreateFrame("Frame", "NSQC4FieldContextMenu", UIParent, "UIDropDownMenuTemplate")
        self._contextMenuFrame = f
        return f
    end

    -- ========================================================================
    -- Показать список пунктов под курсором мыши
    -- ========================================================================
    function QuestsField:ShowContextMenu(menuItems, index)
        if type(menuItems) ~= "table" or #menuItems == 0 then
            return false
        end

        local menuFrame = EnsureMenuFrame(self)
        self._contextMenuItems = menuItems
        self._contextMenuIndex = index

        UIDropDownMenu_Initialize(menuFrame, function(_, level)
            local items = self._contextMenuItems
            local cellIdx = self._contextMenuIndex
            if not items then return end

            for _, item in ipairs(items) do
                local info = UIDropDownMenu_CreateInfo()
                info.text = item.text or ""
                info.notCheckable = true
                info.disabled = item.disabled and true or false
                info.func = function()
                    CloseDropDownMenus()
                    if type(item.func) == "function" then
                        item.func(cellIdx)
                    end
                end
                UIDropDownMenu_AddButton(info, level)
            end
        end, "MENU")

        ToggleDropDownMenu(1, nil, menuFrame, "cursor", 0, 0)
        return true
    end

    function QuestsField:CloseContextMenu()
        CloseDropDownMenus()
    end

    -- ========================================================================
    -- Декларативная привязка меню к ПКМ конкретной клетки
    -- ========================================================================
    function QuestsField:SetCellContextMenu(index, menuItems)
        index = ValidIndex(index)
        if not index then return false end

        self._cellMenus = self._cellMenus or {}

        if type(menuItems) == "table" and #menuItems > 0 then
            self._cellMenus[index] = menuItems
            if self.SetCellOnMouseClick then
                self:SetCellOnMouseClick(index, "RightButton", function(_, idx)
                    local items = self._cellMenus and self._cellMenus[idx]
                    if items then
                        self:ShowContextMenu(items, idx)
                    end
                end)
            end
        else
            self._cellMenus[index] = nil
            if self.ClearCellMouse then
                self:ClearCellMouse(index, "RightButton")
            end
        end

        return true
    end

    function QuestsField:ClearCellContextMenu(index)
        return self:SetCellContextMenu(index, nil)
    end

end, 399)
