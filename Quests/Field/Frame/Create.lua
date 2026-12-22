-- ============================================================================
-- NSQC4 / Quests / Field / Frame / Create
-- Одна логика: создание главного frame поля и 3 общих фреймов-слоёв:
--   1) self.frame          (L)      — bg, terrain, [промежуточный], build
--   2) self._overlayLayer  (L + 5)  — сетка, 9 якорей, expanded, press, hover
--   3) self._movingLayer   (L + 15) — существа в движении (temp)
--
-- Читает: QuestsFieldConst, self.saved.
-- Пишет:  self.frame, self._overlayLayer, self._movingLayer, self.cellSize.
-- ============================================================================

NSQC4.RegisterModule("quests", function()

    local QuestsField = NSQC4.QuestsFieldClass
    local CONST       = NSQC4.QuestsFieldConst
    if not QuestsField or not CONST then return end

    local FRAME_DEBUG = true
    local function dbg(...)
        if FRAME_DEBUG then print("|cffffaa00[FRAME]|r", ...) end
    end

    local COLS, ROWS     = CONST.COLS, CONST.ROWS
    local CELL_GAP       = CONST.CELL_GAP
    local GRID_PADDING   = CONST.GRID_PADDING
    local DEFAULT_CELL   = CONST.DEFAULT_CELL
    local MIN_CELL       = CONST.MIN_CELL
    local MAX_CELL       = CONST.MAX_CELL
    local SCREEN_PERCENT = CONST.SCREEN_PERCENT or 0.9

    local function FrameSizeForCell(cs)
        return cs * COLS + (COLS - 1) * CELL_GAP + GRID_PADDING * 2,
               cs * ROWS + (ROWS - 1) * CELL_GAP + GRID_PADDING * 2
    end
    QuestsField._FrameSizeForCell = FrameSizeForCell

    function QuestsField:MaxCellForScreen()
        local uiW = (UIParent and UIParent:GetWidth())  or 0
        local uiH = (UIParent and UIParent:GetHeight()) or 0
        local minSide = math.min(uiW, uiH)
        if minSide <= 0 then return MAX_CELL end

        local maxSide = minSide * SCREEN_PERCENT
        local byW = (maxSide - (COLS - 1) * CELL_GAP) / COLS
        local byH = (maxSide - (ROWS - 1) * CELL_GAP) / ROWS
        local maxFromScreen = math.floor(math.min(byW, byH))

        if maxFromScreen < MIN_CELL then maxFromScreen = MIN_CELL end
        return math.min(MAX_CELL, maxFromScreen)
    end

    function QuestsField:CreateFrame()
        if self.frame then
            dbg("frame уже существует, возвращаю")
            return self.frame
        end

        if not self.saved then self:Load() end
        local saved = self.saved or {}

        local effMaxCell = self:MaxCellForScreen()

        local cs = math.floor((saved.cellSize or DEFAULT_CELL) + 0.5)
        if cs < MIN_CELL then cs = MIN_CELL end
        if cs > effMaxCell then cs = effMaxCell end

        self.cellSize = cs

        local w0, h0 = FrameSizeForCell(cs)

        dbg(string.format("создаю frame: cs=%d w=%d h=%d", cs, w0, h0))

        local f = CreateFrame("Frame", "NSQC4FieldFrame", UIParent)
        self.frame = f
        f:SetFrameStrata("MEDIUM")
        f:SetMovable(true)
        f:SetClampedToScreen(false)
        f:SetSize(w0, h0)
        f:EnableMouse(false)

        local baseLevel = f:GetFrameLevel()

        -- Слой 2: сетка, 9 якорей, expanded, press, hover
        local overlay = CreateFrame("Frame", nil, f)
        overlay:SetAllPoints(f)
        overlay:SetFrameLevel(baseLevel + 5)
        overlay:EnableMouse(false)
        self._overlayLayer = overlay

        -- Слой 3: существа в движении (temp) поверх всего
        local moving = CreateFrame("Frame", nil, f)
        moving:SetAllPoints(f)
        moving:SetFrameLevel(baseLevel + 15)
        moving:EnableMouse(false)
        self._movingLayer = moving

        if saved.x and saved.y then
            f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", saved.x, saved.y)
            dbg(string.format("позиция из saved: %s, %s", tostring(saved.x), tostring(saved.y)))
        else
            f:SetPoint("CENTER")
            dbg("позиция: CENTER (по умолчанию)")
        end

        f:Hide()
        dbg("frame и 3 слоя созданы и скрыты")
        return f
    end

end, 300)
