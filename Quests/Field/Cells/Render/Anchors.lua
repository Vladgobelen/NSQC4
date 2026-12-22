-- ============================================================================
-- NSQC4 / Quests / Field / Cells / Render / Anchors
-- Одна логика: рендер 9 якорей (сетка 3×3) внутри клетки на _overlayLayer +
-- разворачивание/сворачивание центрального якоря (CENTER).
--
-- Слои на _overlayLayer (WoW 3.3.5):
--   рамка 1px — BORDER
--   иконка    — ARTWORK (в покое) / OVERLAY (если CENTER развёрнут)
--
-- API для игры:
--   SetCellAnchor(index, anchor, spec)
--   ClearCellAnchor(index, anchor)
--   ClearCellAnchors(index)
--   SetCellAnchors(index, anchorsMap)
--   HasCellCenterAnchor(index) → boolean
--   IsCellCenterExpanded(index) → boolean
--   SetCellCenterExpanded(index, expanded) → boolean
--   ToggleCellCenterExpanded(index) → boolean
--   ReflowCellAnchors()
-- ============================================================================

NSQC4.RegisterModule("quests", function()

    local QuestsField = NSQC4.QuestsFieldClass
    local CONST       = NSQC4.QuestsFieldConst
    if not QuestsField or not CONST then return end

    local DEFAULT_ALPHA  = 1.0
    local BORDER_SIZE    = 1
    local EDGE_INSET     = 2
    local EXPANDED_INSET = 2

    local VALID_ANCHORS = {
        TOPLEFT   = true, TOPCENTER = true, TOPRIGHT = true,
        MIDLEFT   = true, CENTER    = true, MIDRIGHT = true,
        BOTLEFT   = true, BOTCENTER = true, BOTRIGHT = true,
    }

    local ANCHOR_LIST = {
        "TOPLEFT",   "TOPCENTER", "TOPRIGHT",
        "MIDLEFT",   "CENTER",    "MIDRIGHT",
        "BOTLEFT",   "BOTCENTER", "BOTRIGHT",
    }

    local function EnsureAnchorSlot(self, index, anchor)
        local layer = self._overlayLayer or self.frame
        if not layer then return nil end

        local c = self:GetCellRenderCache(index)
        if not c then return nil end

        c.anchors = c.anchors or {}
        if not c.anchors[anchor] then
            local tex = layer:CreateTexture(nil, "ARTWORK")
            tex:Hide()

            local borders = {}
            for i = 1, 4 do
                local b = layer:CreateTexture(nil, "BORDER")
                b:SetTexture("Interface\\Buttons\\WHITE8x8")
                b:SetVertexColor(0, 0, 0, 1)
                b:Hide()
                borders[i] = b
            end

            c.anchors[anchor] = {
                tex     = tex,
                borders = borders,
            }
        end
        return c.anchors[anchor]
    end

    local function ApplyBorder(slot, show)
        local b = slot.borders
        if not show then
            for i = 1, 4 do b[i]:Hide() end
            return
        end

        local tex = slot.tex
        local top, bottom, left, right = b[1], b[2], b[3], b[4]

        top:ClearAllPoints()
        top:SetPoint("BOTTOMLEFT",  tex, "TOPLEFT",  -BORDER_SIZE, 0)
        top:SetPoint("BOTTOMRIGHT", tex, "TOPRIGHT",  BORDER_SIZE, 0)
        top:SetHeight(BORDER_SIZE)
        top:Show()

        bottom:ClearAllPoints()
        bottom:SetPoint("TOPLEFT",  tex, "BOTTOMLEFT",  -BORDER_SIZE, 0)
        bottom:SetPoint("TOPRIGHT", tex, "BOTTOMRIGHT",  BORDER_SIZE, 0)
        bottom:SetHeight(BORDER_SIZE)
        bottom:Show()

        left:ClearAllPoints()
        left:SetPoint("TOPRIGHT",    tex, "TOPLEFT",    0, 0)
        left:SetPoint("BOTTOMRIGHT", tex, "BOTTOMLEFT", 0, 0)
        left:SetWidth(BORDER_SIZE)
        left:Show()

        right:ClearAllPoints()
        right:SetPoint("TOPLEFT",    tex, "TOPRIGHT",    0, 0)
        right:SetPoint("BOTTOMLEFT", tex, "BOTTOMRIGHT", 0, 0)
        right:SetWidth(BORDER_SIZE)
        right:Show()
    end

    local function PositionAnchorSlot(self, index, anchor, slot)
        local left, bottom, w, h = self:CellRect(index)
        if not left then return false end

        local c = self:GetCellRenderCache(index)
        local isExpanded = (anchor == "CENTER") and (c and c.centerExpanded)

        if isExpanded then
            local ew = math.max(1, w - EXPANDED_INSET * 2)
            local eh = math.max(1, h - EXPANDED_INSET * 2)
            local tex = slot.tex
            tex:SetDrawLayer("OVERLAY")
            tex:ClearAllPoints()
            tex:SetSize(ew, eh)
            tex:SetPoint("CENTER", self.frame, "BOTTOMLEFT", left + w / 2, bottom + h / 2)
            return true
        end

        local sw = math.max(1, w / 3 - 4)
        local sh = math.max(1, h / 3 - 4)
        local inset = EDGE_INSET

        local cx, cy
        if anchor == "TOPLEFT" then
            cx = left + inset + sw / 2
            cy = bottom + h - inset - sh / 2
        elseif anchor == "TOPCENTER" then
            cx = left + w / 2
            cy = bottom + h - inset - sh / 2
        elseif anchor == "TOPRIGHT" then
            cx = left + w - inset - sw / 2
            cy = bottom + h - inset - sh / 2
        elseif anchor == "MIDLEFT" then
            cx = left + inset + sw / 2
            cy = bottom + h / 2
        elseif anchor == "CENTER" then
            cx = left + w / 2
            cy = bottom + h / 2
        elseif anchor == "MIDRIGHT" then
            cx = left + w - inset - sw / 2
            cy = bottom + h / 2
        elseif anchor == "BOTLEFT" then
            cx = left + inset + sw / 2
            cy = bottom + inset + sh / 2
        elseif anchor == "BOTCENTER" then
            cx = left + w / 2
            cy = bottom + inset + sh / 2
        elseif anchor == "BOTRIGHT" then
            cx = left + w - inset - sw / 2
            cy = bottom + inset + sh / 2
        else
            return false
        end

        local tex = slot.tex
        tex:SetDrawLayer("ARTWORK")
        tex:ClearAllPoints()
        tex:SetSize(sw, sh)
        tex:SetPoint("CENTER", self.frame, "BOTTOMLEFT", cx, cy)
        return true
    end

    local function ApplyAnchorVisual(self, index, anchor)
        local c = self:GetCellRenderCache(index)
        if not c then return false end

        local def = c.spec.anchors and c.spec.anchors[anchor]
        local slot = c.anchors and c.anchors[anchor]

        if not def or not def.texture then
            if anchor == "CENTER" then
                c.centerExpanded = false
            end
            if slot then
                slot.tex:SetTexture(nil)
                slot.tex:Hide()
                ApplyBorder(slot, false)
            end
            return true
        end

        slot = EnsureAnchorSlot(self, index, anchor)
        if not slot then return false end

        if not PositionAnchorSlot(self, index, anchor, slot) then
            slot.tex:Hide()
            ApplyBorder(slot, false)
            return false
        end

        local tex = slot.tex
        tex:SetTexture(def.texture)
        tex:SetTexCoord(0, 1, 0, 1)
        tex:SetVertexColor(def.r or 1, def.g or 1, def.b or 1, def.a or 1)
        tex:SetAlpha(def.alpha or DEFAULT_ALPHA)
        tex:Show()

        local showBorder = (def.border ~= false) and not (anchor == "CENTER" and c.centerExpanded)
        ApplyBorder(slot, showBorder)
        return true
    end

    -- ========================================================================
    -- Публичный API: задать / очистить якоря
    -- ========================================================================
    function QuestsField:SetCellAnchor(index, anchor, spec)
        if not VALID_ANCHORS[anchor] then return false end
        local c = self:GetCellRenderCache(index)
        if not c then return false end

        c.spec.anchors = c.spec.anchors or {}

        if type(spec) == "table" and spec.texture then
            c.spec.anchors[anchor] = {
                texture = spec.texture,
                r       = spec.r,
                g       = spec.g,
                b       = spec.b,
                a       = spec.a,
                alpha   = spec.alpha,
                border  = spec.border,
            }
            if anchor == "CENTER" and spec.expanded ~= nil then
                c.centerExpanded = spec.expanded and true or false
            end
        else
            c.spec.anchors[anchor] = nil
            if anchor == "CENTER" then
                c.centerExpanded = false
            end
        end

        return ApplyAnchorVisual(self, index, anchor)
    end

    function QuestsField:ClearCellAnchor(index, anchor)
        return self:SetCellAnchor(index, anchor, nil)
    end

    function QuestsField:ClearCellAnchors(index)
        local c = self:GetCellRenderCache(index)
        if not c then return false end

        c.spec.anchors = {}
        c.centerExpanded = false
        for _, anchor in ipairs(ANCHOR_LIST) do
            ApplyAnchorVisual(self, index, anchor)
        end
        return true
    end

    function QuestsField:SetCellAnchors(index, anchorsMap)
        local c = self:GetCellRenderCache(index)
        if not c then return false end

        c.spec.anchors = {}
        c.centerExpanded = false
        if type(anchorsMap) == "table" then
            for anchor, spec in pairs(anchorsMap) do
                if VALID_ANCHORS[anchor] and type(spec) == "table" and spec.texture then
                    c.spec.anchors[anchor] = {
                        texture = spec.texture,
                        r       = spec.r,
                        g       = spec.g,
                        b       = spec.b,
                        a       = spec.a,
                        alpha   = spec.alpha,
                        border  = spec.border,
                    }
                    if anchor == "CENTER" and spec.expanded then
                        c.centerExpanded = true
                    end
                end
            end
        end

        for _, anchor in ipairs(ANCHOR_LIST) do
            ApplyAnchorVisual(self, index, anchor)
        end
        return true
    end

    -- ========================================================================
    -- Разворачивание / сворачивание центрального якоря (CENTER)
    -- ========================================================================
    function QuestsField:HasCellCenterAnchor(index)
        local c = self:GetCellRenderCache(index)
        local def = c and c.spec.anchors and c.spec.anchors["CENTER"]
        return (def and def.texture) ~= nil
    end

    function QuestsField:IsCellCenterExpanded(index)
        local c = self:GetCellRenderCache(index)
        return (c and c.centerExpanded) and true or false
    end

    function QuestsField:SetCellCenterExpanded(index, expanded)
        local c = self:GetCellRenderCache(index)
        if not c or not self:HasCellCenterAnchor(index) then return false end

        c.centerExpanded = expanded and true or false
        return ApplyAnchorVisual(self, index, "CENTER")
    end

    function QuestsField:ToggleCellCenterExpanded(index)
        if not self:HasCellCenterAnchor(index) then return false end
        return self:SetCellCenterExpanded(index, not self:IsCellCenterExpanded(index))
    end

    -- ========================================================================
    -- Пересчёт геометрии при ресайзе поля
    -- ========================================================================
    function QuestsField:ReflowCellAnchors()
        if not self._cellRender then return end
        for index, c in pairs(self._cellRender) do
            if c.anchors then
                for anchor, slot in pairs(c.anchors) do
                    if slot.tex and slot.tex:IsShown() then
                        local def = c.spec.anchors and c.spec.anchors[anchor]
                        PositionAnchorSlot(self, index, anchor, slot)
                        local showBorder = (def and def.border ~= false) and not (anchor == "CENTER" and c.centerExpanded)
                        ApplyBorder(slot, showBorder)
                    end
                end
            end
        end
    end

end, 348)
