-- ============================================================================
-- NSQC4 / Quests / Field / Cells / Render / Move
-- Одна логика: анимация перемещения центрального якоря (CENTER)
-- по маршруту точек на верхнем слое _movingLayer рывками каждые STEP_PX (5 px).
--
-- API для игры:
--   MoveCellCenter(path, duration, opts) → moveId | nil
--     path     = { idx1, idx2, ..., idxN }  (минимум 2 клетки)
--     duration = общее время движения в секундах
--     opts     = {
--         id       = string|number,        -- ключ анимации (по умолчанию path[1])
--         expanded = boolean | nil,        -- если nil — берётся из стартовой клетки
--         stepPx   = number | nil,         -- шаг рывка в пикселях (по умолчанию 5)
--         onStep   = function(fromIdx, toIdx),
--         onArrive = function(finalIdx),
--     }
--   StopCellMove(id)
--   StopAllCellMoves()
--   IsCellMoving(id) → boolean
--   SetCellMoveExpanded(id, expanded)
--
-- Отладка: /ns_cellmove on | off | dump
-- ============================================================================

NSQC4.RegisterModule("quests", function()

    local QuestsField = NSQC4.QuestsFieldClass
    local CONST       = NSQC4.QuestsFieldConst
    if not QuestsField or not CONST then return end

    local TOTAL          = CONST.COLS * CONST.ROWS
    local DEFAULT_ALPHA  = 1.0
    local EXPANDED_INSET = 2
    local DEFAULT_STEP   = 5

    local MOVE_DEBUG = true
    local function dbg(...)
        if MOVE_DEBUG then print("|cff00ff88[CELL-MOVE]|r", ...) end
    end

    local function ValidIndex(idx)
        idx = tonumber(idx) or 0
        if idx < 1 or idx > TOTAL then return nil end
        return idx
    end

    -- ========================================================================
    -- Пул текстур на _movingLayer (переиспользуются, без лишних фреймов)
    -- ========================================================================
    local function AcquireMovingTexture(self)
        local layer = self._movingLayer or self._overlayLayer or self.frame
        if not layer then return nil end

        self._movingTexPool = self._movingTexPool or {}
        for _, tex in ipairs(self._movingTexPool) do
            if not tex._inUse then
                tex._inUse = true
                return tex
            end
        end

        local tex = layer:CreateTexture(nil, "OVERLAY")
        tex:Hide()
        tex._inUse = true
        self._movingTexPool[#self._movingTexPool + 1] = tex
        return tex
    end

    local function ReleaseMovingTexture(tex)
        if not tex then return end
        tex._inUse = false
        tex:SetTexture(nil)
        tex:Hide()
    end

    -- ========================================================================
    -- Размер текстуры в пути (свёрнутый 3×3 или развёрнутый на всю клетку)
    -- ========================================================================
    local function MovingSizeForCell(self, index, expanded)
        local _, _, w, h = self:CellRect(index)
        w = w or CONST.DEFAULT_CELL
        h = h or CONST.DEFAULT_CELL

        if expanded then
            return math.max(1, w - EXPANDED_INSET * 2),
                   math.max(1, h - EXPANDED_INSET * 2)
        end
        return math.max(1, w / 3 - 4),
               math.max(1, h / 3 - 4)
    end

    -- ========================================================================
    -- Обновление одного кадра для всех активных анимаций
    -- ========================================================================
    local function UpdateMoves(self)
        local moves = self._activeMoves
        if not moves or not next(moves) then
            if self._movingLayer then
                self._movingLayer:SetScript("OnUpdate", nil)
            end
            return
        end

        local now = GetTime()
        local finished = nil

        for id, m in pairs(moves) do
            local path = m.path
            local segments = #path - 1
            local elapsed = now - m.startedAt
            local progress = (m.duration > 0) and (elapsed / m.duration) or 1
            if progress >= 1 then progress = 1 end

            local segFloat = progress * segments
            local segIdx = math.floor(segFloat) + 1
            if segIdx > segments then segIdx = segments end
            local localT = segFloat - (segIdx - 1)
            if progress >= 1 then localT = 1 end

            local fromIdx = path[segIdx]
            local toIdx   = path[segIdx + 1]

            if m.lastSeg ~= segIdx then
                m.lastSeg = segIdx
                if m.onStep then
                    pcall(m.onStep, fromIdx, toIdx)
                end
            end

            local x1, y1 = self:CellCenterXY(fromIdx)
            local x2, y2 = self:CellCenterXY(toIdx)
            if x1 and x2 then
                local dx = x2 - x1
                local dy = y2 - y1
                local dist = math.sqrt(dx * dx + dy * dy)
                local stepPx = m.stepPx or DEFAULT_STEP

                local snappedT
                if localT >= 1 or dist <= 0 or stepPx <= 0 then
                    snappedT = localT
                else
                    local passed = dist * localT
                    local snappedDist = math.floor(passed / stepPx) * stepPx
                    snappedT = snappedDist / dist
                end

                local cx = x1 + dx * snappedT
                local cy = y1 + dy * snappedT
                local mw, mh = MovingSizeForCell(self, toIdx, m.expanded)

                if m.lastCx ~= cx or m.lastCy ~= cy or m.lastW ~= mw or m.lastH ~= mh then
                    m.lastCx, m.lastCy, m.lastW, m.lastH = cx, cy, mw, mh
                    m.tex:ClearAllPoints()
                    m.tex:SetSize(mw, mh)
                    m.tex:SetPoint("CENTER", self.frame, "BOTTOMLEFT", cx, cy)
                end
            end

            if progress >= 1 then
                finished = finished or {}
                finished[#finished + 1] = id
            end
        end

        if finished then
            for _, id in ipairs(finished) do
                local m = moves[id]
                moves[id] = nil
                if m then
                    ReleaseMovingTexture(m.tex)
                    local destIdx = m.path[#m.path]
                    local spec = m.spec
                    spec.expanded = m.expanded
                    self:SetCellAnchor(destIdx, "CENTER", spec)
                    dbg(string.format("финиш id=%s -> клетка %d (expanded=%s)",
                        tostring(id), destIdx, tostring(m.expanded)))
                    if m.onArrive then
                        pcall(m.onArrive, destIdx)
                    end
                end
            end
        end

        if not next(moves) and self._movingLayer then
            self._movingLayer:SetScript("OnUpdate", nil)
        end
    end

    local function EnsureDriver(self)
        local layer = self._movingLayer or self._overlayLayer or self.frame
        if not layer then return end
        if not layer:GetScript("OnUpdate") then
            layer:SetScript("OnUpdate", function()
                UpdateMoves(self)
            end)
        end
    end

    -- ========================================================================
    -- Публичный API
    -- ========================================================================
    function QuestsField:MoveCellCenter(path, duration, opts)
        if type(path) ~= "table" or #path < 2 then
            dbg("MoveCellCenter: path должен содержать минимум 2 точки")
            return nil
        end

        local cleanPath = {}
        for i, rawIdx in ipairs(path) do
            local idx = ValidIndex(rawIdx)
            if not idx then
                dbg("MoveCellCenter: неверный индекс точки:", tostring(rawIdx))
                return nil
            end
            cleanPath[i] = idx
        end

        local startIdx = cleanPath[1]
        local c = self:GetCellRenderCache(startIdx)
        local centerSpec = c and c.spec.anchors and c.spec.anchors["CENTER"]
        if not centerSpec or not centerSpec.texture then
            dbg("MoveCellCenter: в стартовой клетке", startIdx, "пустой якорь CENTER")
            return nil
        end

        opts = opts or {}
        local id = opts.id or startIdx

        if self._activeMoves and self._activeMoves[id] then
            self:StopCellMove(id)
        end

        local expanded
        if opts.expanded ~= nil then
            expanded = opts.expanded and true or false
        else
            expanded = self:IsCellCenterExpanded(startIdx)
        end

        local savedSpec = {
            texture  = centerSpec.texture,
            r        = centerSpec.r,
            g        = centerSpec.g,
            b        = centerSpec.b,
            a        = centerSpec.a,
            alpha    = centerSpec.alpha,
            border   = centerSpec.border,
            expanded = expanded,
        }
        self:ClearCellAnchor(startIdx, "CENTER")

        local tex = AcquireMovingTexture(self)
        if not tex then return nil end

        tex:SetTexture(savedSpec.texture)
        tex:SetTexCoord(0, 1, 0, 1)
        tex:SetVertexColor(savedSpec.r or 1, savedSpec.g or 1, savedSpec.b or 1, savedSpec.a or 1)
        tex:SetAlpha(savedSpec.alpha or DEFAULT_ALPHA)

        local sx, sy = self:CellCenterXY(startIdx)
        local mw, mh = MovingSizeForCell(self, startIdx, expanded)
        if sx and sy then
            tex:ClearAllPoints()
            tex:SetSize(mw, mh)
            tex:SetPoint("CENTER", self.frame, "BOTTOMLEFT", sx, sy)
        end
        tex:Show()

        self._activeMoves = self._activeMoves or {}
        self._activeMoves[id] = {
            id        = id,
            path      = cleanPath,
            duration  = math.max(0, tonumber(duration) or 0),
            startedAt = GetTime(),
            expanded  = expanded,
            stepPx    = tonumber(opts.stepPx) or DEFAULT_STEP,
            spec      = savedSpec,
            tex       = tex,
            onStep    = opts.onStep,
            onArrive  = opts.onArrive,
            lastSeg   = 0,
            lastCx    = sx,
            lastCy    = sy,
            lastW     = mw,
            lastH     = mh,
        }

        EnsureDriver(self)

        dbg(string.format("старт id=%s path=[%s] duration=%.2fс stepPx=%d expanded=%s",
            tostring(id), table.concat(cleanPath, "->"),
            self._activeMoves[id].duration, self._activeMoves[id].stepPx, tostring(expanded)))

        return id
    end

    function QuestsField:StopCellMove(id)
        local moves = self._activeMoves
        if not moves or not moves[id] then return false end

        local m = moves[id]
        moves[id] = nil
        ReleaseMovingTexture(m.tex)

        local curIdx = m.path[m.lastSeg > 0 and m.lastSeg or 1]
        m.spec.expanded = m.expanded
        self:SetCellAnchor(curIdx, "CENTER", m.spec)

        if not next(moves) and self._movingLayer then
            self._movingLayer:SetScript("OnUpdate", nil)
        end

        dbg("остановлено id=", tostring(id), "на клетке", curIdx)
        return true
    end

    function QuestsField:StopAllCellMoves()
        local moves = self._activeMoves
        if not moves then return 0 end
        local count = 0
        local ids = {}
        for id in pairs(moves) do ids[#ids + 1] = id end
        for _, id in ipairs(ids) do
            if self:StopCellMove(id) then count = count + 1 end
        end
        return count
    end

    function QuestsField:IsCellMoving(id)
        return (self._activeMoves and self._activeMoves[id]) ~= nil
    end

    function QuestsField:SetCellMoveExpanded(id, expanded)
        local m = self._activeMoves and self._activeMoves[id]
        if not m then return false end
        m.expanded = expanded and true or false
        return true
    end

    -- ========================================================================
    -- Слэш-команда отладки
    -- ========================================================================
    SLASH_NSCELLMOVE1 = "/ns_cellmove"
    SlashCmdList["NSCELLMOVE"] = function(msg)
        local cmd = (msg or ""):lower():match("^(%S*)")
        local f = NSQC4.Field
        if cmd == "on" then
            MOVE_DEBUG = true
            print("[CELL-MOVE] DEBUG = true")
        elseif cmd == "off" then
            MOVE_DEBUG = false
            print("[CELL-MOVE] DEBUG = false")
        elseif cmd == "dump" then
            local n = 0
            if f and f._activeMoves then
                for id, m in pairs(f._activeMoves) do
                    n = n + 1
                    print(string.format("[CELL-MOVE] id=%s path=[%s] exp=%s step=%dpx",
                        tostring(id), table.concat(m.path, "->"),
                        tostring(m.expanded), m.stepPx or DEFAULT_STEP))
                end
            end
            print("[CELL-MOVE] активных перемещений:", n)
        else
            print("[CELL-MOVE] /ns_cellmove on | off | dump")
        end
    end

end, 349)
