-- ============================================================================
-- NSQC4 / Quests / Field / Cells / Create
-- Одна логика: сетка 10×10 ЛИНИЯМИ (20 текстур) на _overlayLayer.
--
-- Слои на _overlayLayer (WoW 3.3.5):
--   линии  BACKGROUND (поверх построек frame, но под якорями и ховером)
--   press  OVERLAY
-- ============================================================================

NSQC4.RegisterModule("quests", function()

    local QuestsField = NSQC4.QuestsFieldClass
    local CONST       = NSQC4.QuestsFieldConst
    if not QuestsField or not CONST then return end

    local COLS, ROWS = CONST.COLS, CONST.ROWS

    local LINE_COLOR  = { 0.5, 0.5, 0.5, 1 }
    local PRESS_ALPHA = 0.35

    function QuestsField:CreateCells()
        if self.gridLines then return self.gridLines end

        local layer = self._overlayLayer or self.frame
        if not layer then return nil end

        local lines = { v = {}, h = {} }

        -- Вертикальные линии: COLS + 1
        for i = 1, COLS + 1 do
            local tex = layer:CreateTexture(nil, "BACKGROUND")
            tex:SetTexture("Interface\\Buttons\\WHITE8x8")
            tex:SetVertexColor(LINE_COLOR[1], LINE_COLOR[2], LINE_COLOR[3], LINE_COLOR[4])
            tex:SetWidth(1)
            tex:Hide()
            lines.v[i] = tex
        end

        -- Горизонтальные линии: ROWS + 1
        for i = 1, ROWS + 1 do
            local tex = layer:CreateTexture(nil, "BACKGROUND")
            tex:SetTexture("Interface\\Buttons\\WHITE8x8")
            tex:SetVertexColor(LINE_COLOR[1], LINE_COLOR[2], LINE_COLOR[3], LINE_COLOR[4])
            tex:SetHeight(1)
            tex:Hide()
            lines.h[i] = tex
        end

        -- «Вдавливание» клетки при клике — одна текстура, не 100
        local press = layer:CreateTexture(nil, "OVERLAY")
        press:SetTexture("Interface\\Buttons\\WHITE8x8")
        press:SetVertexColor(0, 0, 0, PRESS_ALPHA)
        press:Hide()

        self.gridLines = lines
        self._pressTex = press

        return lines
    end

end, 320)
