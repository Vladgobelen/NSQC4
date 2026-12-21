-- ============================================================================
-- NSQC4 / Quests / Field / Cells / Hover
-- Одна логика: ховер по клеткам без лишних фреймов (одна текстура _hoverTex).
-- Подписан строго через единую шину мыши (AddMouseHandler → "move" / "leave").
--
-- API:
--   GetHoveredCell() → index | nil
--   SetCellHoverHighlight(index, r, g, b, a)
--   SetCellOnEnter(index, fn)   -- fn(index)
--   SetCellOnLeave(index, fn)   -- fn(index)
--   RefreshCellHover()
--
-- Отладка: /ns_hover on | off | dump
-- ============================================================================

NSQC4.RegisterModule("quests", function()

    local QuestsField = NSQC4.QuestsFieldClass
    local CONST       = NSQC4.QuestsFieldConst
    local field       = NSQC4.Field
    if not QuestsField or not CONST or not field then return end

    local TOTAL = CONST.COLS * CONST.ROWS
    local DEFAULT_COLOR = { 1.0, 0.85, 0.0, 0.25 }

    local HOVER_DEBUG = true
    local function dbg(...)
        if HOVER_DEBUG then print("|cff00ffff[HOVER]|r", ...) end
    end

    local function EnsureHoverTexture(self)
        if self._hoverTex then return self._hoverTex end
        local f = self.frame
        if not f then return nil end

        local tex = f:CreateTexture(nil, "OVERLAY", nil, 6)
        tex:SetTexture("Interface\\Buttons\\WHITE8x8")
        tex:SetVertexColor(DEFAULT_COLOR[1], DEFAULT_COLOR[2], DEFAULT_COLOR[3], DEFAULT_COLOR[4])
        tex:Hide()

        self._hoverTex = tex
        return tex
    end

    local function ApplyHoverVisual(self, index)
        local tex = EnsureHoverTexture(self)
        if not tex then return end

        if not index then
            tex:Hide()
            return
        end

        local left, bottom, w, h = self:CellRect(index)
        if not left then
            tex:Hide()
            return
        end

        local hl = self._cellHoverColors and self._cellHoverColors[index] or DEFAULT_COLOR
        tex:SetVertexColor(hl[1] or 1, hl[2] or 0.85, hl[3] or 0, hl[4] or 0.25)

        tex:ClearAllPoints()
        tex:SetPoint("BOTTOMLEFT", self.frame, "BOTTOMLEFT", left, bottom)
        tex:SetSize(w, h)
        tex:Show()
    end

    local function SetHoveredCell(self, newCell)
        local oldCell = self._hoveredCell
        if newCell == oldCell then return end

        if oldCell then
            dbg("leave cell:", oldCell)
            if self.HideCellTooltip then self:HideCellTooltip() end
            local onLeave = self._cellOnLeave and self._cellOnLeave[oldCell]
            if onLeave then onLeave(oldCell) end
        end

        self._hoveredCell = newCell
        ApplyHoverVisual(self, newCell)

        if newCell then
            dbg("enter cell:", newCell)
            if self.ShowCellTooltip then self:ShowCellTooltip(newCell) end
            local onEnter = self._cellOnEnter and self._cellOnEnter[newCell]
            if onEnter then onEnter(newCell) end
        end
    end

    function QuestsField:GetHoveredCell()
        return self._hoveredCell
    end

    function QuestsField:SetCellHoverHighlight(index, r, g, b, a)
        index = tonumber(index) or 0
        if index < 1 or index > TOTAL then return end
        self._cellHoverColors = self._cellHoverColors or {}
        if r == nil then
            self._cellHoverColors[index] = nil
        else
            self._cellHoverColors[index] = { r, g or r, b or r, a or 0.25 }
        end
        if self._hoveredCell == index then
            ApplyHoverVisual(self, index)
        end
    end

    function QuestsField:SetCellOnEnter(index, fn)
        index = tonumber(index) or 0
        if index < 1 or index > TOTAL then return end
        self._cellOnEnter = self._cellOnEnter or {}
        self._cellOnEnter[index] = fn
    end

    function QuestsField:SetCellOnLeave(index, fn)
        index = tonumber(index) or 0
        if index < 1 or index > TOTAL then return end
        self._cellOnLeave = self._cellOnLeave or {}
        self._cellOnLeave[index] = fn
    end

    function QuestsField:RefreshCellHover()
        ApplyHoverVisual(self, self._hoveredCell)
        if self._hoveredCell and self.RefreshCellTooltip then
            self:RefreshCellTooltip(self._hoveredCell)
        end
    end

    if type(field.AddMouseHandler) == "function" then
        field:AddMouseHandler(function(x, y, button, event)
            if event == "leave" then
                SetHoveredCell(field, nil)
                return false
            end

            if event == "move" then
                local index = field:HitCell(x, y)
                SetHoveredCell(field, index)
                return false
            end

            return false
        end)
    end

    SLASH_NSHOVER1 = "/ns_hover"
    SlashCmdList["NSHOVER"] = function(msg)
        local cmd = (msg or ""):lower():match("^(%S*)")
        local f = NSQC4.Field
        if cmd == "on" then
            HOVER_DEBUG = true
            print("[HOVER] DEBUG = true")
        elseif cmd == "off" then
            HOVER_DEBUG = false
            print("[HOVER] DEBUG = false")
        elseif cmd == "dump" then
            print("[HOVER] hoveredCell =", tostring(f and f._hoveredCell),
                  "texShown =", tostring(f and f._hoverTex and f._hoverTex:IsShown()),
                  "tooltipCell =", tostring(f and f._tooltipCell))
        else
            print("[HOVER] /ns_hover on | off | dump")
        end
    end

end, 396)
