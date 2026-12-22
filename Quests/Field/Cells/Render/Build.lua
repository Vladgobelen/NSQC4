-- ============================================================================
-- NSQC4 / Quests / Field / Cells / Render / Build
-- Одна логика: слой «постройки» (OVERLAY на базовом frame — выше земли BORDER
-- и промежуточного ARTWORK, но ниже сетки и якорей на _overlayLayer).
--
-- API для игры:
--   SetCellBuild(index, spec)   -- spec = { texture, r, g, b, a, alpha } | nil
--   ClearCellBuild(index)
--   ReflowCellBuild()           -- пересчёт геометрии (ресайз / borderless)
-- ============================================================================

NSQC4.RegisterModule("quests", function()

    local QuestsField = NSQC4.QuestsFieldClass
    local CONST       = NSQC4.QuestsFieldConst
    if not QuestsField or not CONST then return end

    local DEFAULT_ALPHA = 1.0

    local function EnsureBuildTexture(self, index)
        local f = self.frame
        if not f then return nil end

        local c = self:GetCellRenderCache(index)
        if not c then return nil end

        if not c.build then
            local tex = f:CreateTexture(nil, "OVERLAY")
            tex:Hide()
            c.build = tex
        end
        return c.build
    end

    local function PositionBuildTexture(self, index, tex)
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

    local function ApplyBuildVisual(self, index)
        local c = self:GetCellRenderCache(index)
        if not c then return false end

        local def = c.spec and c.spec.build
        if not def or not def.texture then
            if c.build then
                c.build:SetTexture(nil)
                c.build:Hide()
            end
            return true
        end

        local tex = EnsureBuildTexture(self, index)
        if not tex then return false end

        if not PositionBuildTexture(self, index, tex) then
            tex:Hide()
            return false
        end

        tex:SetTexture(def.texture)
        tex:SetTexCoord(0, 1, 0, 1)
        tex:SetVertexColor(def.r or 1, def.g or 1, def.b or 1, def.a or 1)
        tex:SetAlpha(def.alpha or DEFAULT_ALPHA)
        tex:Show()
        return true
    end

    function QuestsField:SetCellBuild(index, spec)
        local c = self:GetCellRenderCache(index)
        if not c then return false end

        if type(spec) == "table" and spec.texture then
            c.spec.build = {
                texture = spec.texture,
                r       = spec.r,
                g       = spec.g,
                b       = spec.b,
                a       = spec.a,
                alpha   = spec.alpha,
            }
        else
            c.spec.build = nil
        end

        return ApplyBuildVisual(self, index)
    end

    function QuestsField:ClearCellBuild(index)
        return self:SetCellBuild(index, nil)
    end

    function QuestsField:ReflowCellBuild()
        if not self._cellRender then return end
        for index, c in pairs(self._cellRender) do
            if c.build and c.build:IsShown() then
                PositionBuildTexture(self, index, c.build)
            end
        end
    end

end, 347)
