-- ============================================================================
-- NSQC4 / Quests / Field / Cells / Render / Terrain
-- Одна логика: слой «ландшафт» (BORDER) на общем frame.
--
-- API для игры:
--   SetCellTerrain(index, spec)   -- spec = { texture, r, g, b, a, alpha, highlight } | nil
--   ClearCellTerrain(index)
--   SetCellSelectTint(index, r, g, b, a)
--   ClearCellSelectTint(index)
--   GetCellSelectTint(index) → { r, g, b, a } | nil
--   ReflowCellTerrain()           -- пересчёт геометрии (ресайз / borderless)
-- ============================================================================

NSQC4.RegisterModule("quests", function()

    local QuestsField = NSQC4.QuestsFieldClass
    local CONST       = NSQC4.QuestsFieldConst
    if not QuestsField or not CONST then return end

    local DEFAULT_ALPHA = 1.0

    local function EnsureTerrainTexture(self, index)
        local f = self.frame
        if not f then return nil end

        local c = self:GetCellRenderCache(index)
        if not c then return nil end

        if not c.terrain then
            local tex = f:CreateTexture(nil, "BORDER")
            tex:Hide()
            c.terrain = tex
        end
        return c.terrain
    end

    local function PositionTerrainTexture(self, index, tex)
        local left, bottom, w, h = self:CellRect(index)
        if not left then return false end

        local inset = (self.IsBorderless and self:IsBorderless()) and 0 or 1
        local rw = w - inset * 2
        local rh = h - inset * 2
        if rw < 1 then rw = 1 end
        if rh < 1 then rh = 1 end

        tex:ClearAllPoints()
        tex:SetPoint("BOTTOMLEFT", self.frame, "BOTTOMLEFT", left + inset, bottom + inset)
        tex:SetSize(rw, rh)
        return true
    end

    local function ApplyTerrainVisual(self, index)
        local c = self:GetCellRenderCache(index)
        if not c then return false end

        local def = c.spec and c.spec.terrain
        if not def or not def.texture then
            if c.terrain then
                c.terrain:SetTexture(nil)
                c.terrain:Hide()
            end
            return true
        end

        local tex = EnsureTerrainTexture(self, index)
        if not tex then return false end

        if not PositionTerrainTexture(self, index, tex) then
            tex:Hide()
            return false
        end

        local r, g, b, a = def.r or 1, def.g or 1, def.b or 1, def.a or 1
        local hl = c.selectTint or def.highlight
        if hl then
            r = hl.r or hl[1] or r
            g = hl.g or hl[2] or g
            b = hl.b or hl[3] or b
            a = hl.a or hl[4] or a
        end

        tex:SetTexture(def.texture)
        tex:SetTexCoord(0, 1, 0, 1)
        tex:SetVertexColor(r, g, b, a)
        tex:SetAlpha(def.alpha or DEFAULT_ALPHA)
        tex:Show()
        return true
    end

    function QuestsField:SetCellTerrain(index, spec)
        local c = self:GetCellRenderCache(index)
        if not c then return false end

        if type(spec) == "table" and spec.texture then
            c.spec.terrain = {
                texture   = spec.texture,
                r         = spec.r,
                g         = spec.g,
                b         = spec.b,
                a         = spec.a,
                alpha     = spec.alpha,
                highlight = spec.highlight,
            }
        else
            c.spec.terrain = nil
        end

        return ApplyTerrainVisual(self, index)
    end

    function QuestsField:ClearCellTerrain(index)
        return self:SetCellTerrain(index, nil)
    end

    function QuestsField:SetCellSelectTint(index, r, g, b, a)
        local c = self:GetCellRenderCache(index)
        if not c then return false end

        if r == nil then
            c.selectTint = nil
        else
            c.selectTint = { r = r, g = g or r, b = b or r, a = a or 1 }
        end

        return ApplyTerrainVisual(self, index)
    end

    function QuestsField:ClearCellSelectTint(index)
        return self:SetCellSelectTint(index, nil)
    end

    function QuestsField:GetCellSelectTint(index)
        local c = self:GetCellRenderCache(index)
        return c and c.selectTint or nil
    end

    function QuestsField:ReflowCellTerrain()
        if not self._cellRender then return end
        for index, c in pairs(self._cellRender) do
            if c.terrain and c.terrain:IsShown() then
                PositionTerrainTexture(self, index, c.terrain)
            end
        end
    end

end, 346)
