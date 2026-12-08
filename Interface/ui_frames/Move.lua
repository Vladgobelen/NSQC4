-- ============================================================================
-- NSQC4 / Interface / ui_frames / Move
-- Перемещение фреймов. Модуль "ui_frames_move".
-- Клиент: WoW 3.3.5a (12340). Без C_Timer и retail-API.
-- БЕЗ ЛЮБЫХ РАСЧЁТОВ. Сохраняем сырой GetPoint(i) как есть.
-- Применяем сырой SetPoint(point, relativeTo, relativePoint, x, y) как есть.
-- relativeTo сохраняем по имени, если есть имя; иначе UIParent (фолбэк).
-- На OnShow фрейма применяем сохранённую позицию ПОВТОРНО несколько раз
-- с задержкой, чтобы перебить Blizzard/Bartender, которые до-привязывают
-- фрейм ПОСЛЕ OnShow.
-- Применяем позиции при входе в мир, при смене локации (ZONE_CHANGED /
-- ZONE_CHANGED_NEW_AREA) и при выходе из боя.
-- Страж привязки: каждый кадр сверяет точки с сохранёнными. Blizzard
-- ДОБАВЛЯЕТ свой якорь без ClearAllPoints, от этого n растёт и фрейм уезжает.
-- Отладка: /nsfcm dbg on | /nsdbg. Лог пишется в nsDbc4.moveDebug.
-- ============================================================================
SLASH_NS_FCMOVE1 = "/ns_fcmove"
SLASH_NS_FCMOVE2 = "/nsfcm"
SlashCmdList["NS_FCMOVE"] = function(msg)
if not NSQC4 or not NSQC4._FramesMoveDispatch then
print("|cFFFFFF00NSQC4:|r модуль перемещения ещё не инициализирован.")
return
end
NSQC4._FramesMoveDispatch(msg or "")
end
NSQC4.RegisterModule("ui_frames_move", function()
-- ========================================================================
-- Хранилище
-- ========================================================================
if type(nsDbc4) ~= "table" then nsDbc4 = {} end
nsDbc4.settings = nsDbc4.settings or {}
nsDbc4.settings.framesMove = nsDbc4.settings.framesMove or {}
local globalMove = nsDbc4.settings.framesMove
globalMove.chars = globalMove.chars or {}
local charKey = (UnitName("player") or "Unknown") .. " - " .. (GetRealmName() or "Unknown")
globalMove.chars[charKey] = globalMove.chars[charKey] or {}
local db = globalMove.chars[charKey]
db.frames = db.frames or {}
db.captureDelay = tonumber(db.captureDelay) or 5
if db.reapplyOnShow == nil then db.reapplyOnShow = true end
if db.debug == nil then db.debug = false end
local function Msg(text) print("|cFF00FF00NSQC4:|r " .. text) end
local function Warn(text) print("|cFFFFFF00NSQC4:|r " .. text) end
-- ========================================================================
-- Диагностика / отладка. По умолчанию выключена.
-- Включение: /nsfcm dbg on  или  /nsdbg on
-- Лог лежит в nsDbc4.moveDebug и попадает в SavedVariables при выходе.
-- Флаг db.debug сохраняется, поэтому хуки ставятся сразу при загрузке
-- модуля и ловят вход в мир, а не только то, что после ручного ввода.
-- ========================================================================
local DBG_MAX = 400
local dbgOn = false
local dbgHooksDone = false
local dbgWatch = {}
local dbgSigs = {}
local dbgLastFix = {}
nsDbc4.moveDebug = nsDbc4.moveDebug or {}
local dbgLog = nsDbc4.moveDebug
local function DBG(text)
    if not dbgOn then return end
    dbgLog[#dbgLog + 1] = string.format("%.3f %s", GetTime(), text)
    if #dbgLog > DBG_MAX then table.remove(dbgLog, 1) end
end
local function DbgPoints(frame)
    local n = frame.GetNumPoints and frame:GetNumPoints() or 0
    local parts = { "n=" .. n }
    for i = 1, n do
        local pt, rel, rp, x, y = frame:GetPoint(i)
        parts[#parts + 1] = i .. ":" .. tostring(pt) .. "->"
            .. tostring(rel and rel.GetName and rel:GetName() or "nil")
            .. "." .. tostring(rp) .. " ofs " .. tostring(x) .. "," .. tostring(y)
    end
    return table.concat(parts, " | ")
end
local function DbgSignature(frame)
    local p = frame:GetParent()
    return "scale=" .. tostring(frame:GetEffectiveScale())
        .. " rect=" .. tostring(frame:GetLeft()) .. "," .. tostring(frame:GetTop())
        .. "," .. tostring(frame:GetWidth()) .. "," .. tostring(frame:GetHeight())
        .. " shown=" .. tostring(frame:IsShown())
        .. " parent=" .. tostring(p and p.GetName and p:GetName() or "?")
        .. " | " .. DbgPoints(frame)
end
local function DbgWatch(name)
    local frame = _G[name]
    if not frame then
        DBG("watch: нет фрейма " .. tostring(name))
        return false
    end
    if dbgWatch[frame] then return true end
    dbgWatch[frame] = name
    dbgSigs[name] = nil
    DBG("watch: " .. name)
    return true
end
local function DbgWatchSaved()
    for key in pairs(db.frames) do DbgWatch(key) end
end
local dbgMovers = {
    "UIParent_ManageFramePositions",
    "MultiActionBar_Update",
    "PetActionBar_Update",
    "PetActionBar_UpdateCooldowns",
    "ShapeshiftBar_Update",
    "PossessBar_Update",
    "MultiCastActionBar_Update",
    "FCF_DockUpdate",
}
-- hooksecurefunc снять нельзя, поэтому ставим один раз, а дальше
-- фильтр по dbgOn делает их пустыми. Оверхед — одно сравнение.
local function DbgInstallHooks()
    if dbgHooksDone then return end
    dbgHooksDone = true
    local mt = getmetatable(UIParent)
    mt = mt and mt.__index
    if type(mt) == "table" then
        local methods = {
            "SetPoint", "ClearAllPoints", "SetAllPoints",
            "SetParent", "SetScale", "SetWidth", "SetHeight",
        }
        for _, m in ipairs(methods) do
            if type(mt[m]) == "function" then
                hooksecurefunc(mt, m, function(s)
                    if not dbgOn then return end
                    local name = dbgWatch[s]
                    if not name then return end
                    DBG(m .. " " .. name .. "\n" .. debugstack(2, 6, 0))
                end)
            end
        end
    end
    for _, name in ipairs(dbgMovers) do
        if type(_G[name]) == "function" then
            hooksecurefunc(name, function() DBG("call " .. name) end)
        end
    end
end
local dbgFrame = CreateFrame("Frame")
local dbgAcc = 0
local dbgEvents = {
    "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD",
    "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA",
    "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED",
    "UNIT_PET", "PET_BAR_UPDATE", "PET_UI_UPDATE",
    "UPDATE_SHAPESHIFT_FORM", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BINDINGS",
    "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE",
    "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED",
}
dbgFrame:SetScript("OnEvent", function(_, event) DBG("event " .. event) end)
local function DbgOnUpdate(_, elapsed)
    dbgAcc = dbgAcc + elapsed
    if dbgAcc < 0.05 then return end
    dbgAcc = 0
    for frame, name in pairs(dbgWatch) do
        local s = DbgSignature(frame)
        if dbgSigs[name] ~= s then
            DBG("CHANGE " .. name .. "\n  было: " .. tostring(dbgSigs[name])
                .. "\n  стало: " .. s)
            dbgSigs[name] = s
        end
    end
end
local function DbgSetEnabled(state, quiet)
    dbgOn = state and true or false
    db.debug = dbgOn
    if dbgOn then
        DbgInstallHooks()
        DbgWatchSaved()
        for _, e in ipairs(dbgEvents) do pcall(dbgFrame.RegisterEvent, dbgFrame, e) end
        dbgFrame:SetScript("OnUpdate", DbgOnUpdate)
        DBG("=== debug on ===")
        if not quiet then
            Msg("отладка включена. /nsdbg — лог, /nsdbg off — выключить")
        end
    else
        dbgFrame:SetScript("OnUpdate", nil)
        for _, e in ipairs(dbgEvents) do pcall(dbgFrame.UnregisterEvent, dbgFrame, e) end
        if not quiet then Msg("отладка выключена") end
    end
end
local function DbgCommand(arg)
    arg = arg or ""
    local cmd, rest = arg:match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()
    rest = rest or ""
    if cmd == "on" then
        DbgSetEnabled(true)
    elseif cmd == "off" then
        DbgSetEnabled(false)
    elseif cmd == "clear" then
        for i = #dbgLog, 1, -1 do dbgLog[i] = nil end
        Msg("лог отладки очищен")
    elseif cmd == "watch" then
        if rest ~= "" then
            DbgInstallHooks()
            if DbgWatch(rest) then Msg("отслеживается: " .. rest) end
        else
            Warn("укажи имя фрейма")
        end
    elseif cmd == "list" then
        for _, name in pairs(dbgWatch) do print(name) end
        print("отладка: " .. (dbgOn and "вкл" or "выкл") .. ", записей: " .. #dbgLog)
    elseif cmd == "rect" then
        local frame = _G[rest]
        if frame then
            print(DbgSignature(frame))
        else
            Warn("нет фрейма " .. tostring(rest))
        end
    else
        local n = tonumber(cmd) or tonumber(rest) or 40
        local from = math.max(1, #dbgLog - n + 1)
        for i = from, #dbgLog do print(dbgLog[i]) end
        print("|cFF00FF00NSQC4:|r записей: " .. #dbgLog
            .. " (отладка " .. (dbgOn and "вкл" or "выкл") .. ")")
    end
end
SLASH_NSDBG1 = "/nsdbg"
SlashCmdList["NSDBG"] = function(msg) DbgCommand(msg or "") end
-- ========================================================================
-- Сырое снятие/применение точек. Никаких расчётов.
-- relativeTo храним по имени; если имени нет — фолбэк UIParent.
-- ========================================================================
local function CapturePoints(frame)
    local n = frame.GetNumPoints and frame:GetNumPoints() or 0
    if n <= 0 then return nil end
    local pts = {}
    for i = 1, n do
        local point, relativeTo, relativePoint, x, y = frame:GetPoint(i)
        if not point then return nil end
        relativeTo = relativeTo or UIParent
        local relName = (relativeTo.GetName and relativeTo:GetName()) or nil
        pts[#pts + 1] = {
            point         = point,
            relativeTo    = relName,
            relativePoint = relativePoint,
            x             = x or 0,
            y             = y or 0,
        }
    end
    return pts
end
local function ApplyPoints(frame, pts)
    if not frame or not pts or #pts == 0 then return false end
    frame:ClearAllPoints()
    for _, p in ipairs(pts) do
        local rel = (p.relativeTo and _G[p.relativeTo]) or UIParent
        frame:SetPoint(p.point, rel, p.relativePoint, p.x, p.y)
    end
    return true
end
local function FormatPoints(pts)
    if not pts or #pts == 0 then return "нет данных" end
    local parts = {}
    for _, p in ipairs(pts) do
        parts[#parts + 1] = string.format("%s -> %s.%s ofs(%.1f, %.1f)",
            tostring(p.point), tostring(p.relativeTo or "UIParent"),
            tostring(p.relativePoint), p.x or 0, p.y or 0)
    end
    return table.concat(parts, "; ")
end
-- ========================================================================
-- Дефолт: сырой снимок всех точек, один раз.
-- ========================================================================
local function EnsureDefault(frameName)
    local frame = _G[frameName]
    if not frame then return end
    local data = db.frames[frameName]
    if not data then
        data = {}
        db.frames[frameName] = data
    end
    if data.defaultPoints then return end
    local pts = CapturePoints(frame)
    if not pts then return end
    data.defaultPoints = pts
end
local function EnsureAllDefaults()
    for key in pairs(db.frames) do
        EnsureDefault(key)
    end
end
-- ========================================================================
-- Штатные Blizzard-функции возврата protected-фреймов.
-- MainMenuBar_UpdatePosition в 3.3.5a НЕТ — не вызывать.
-- ========================================================================
local function CallBlizzardReset(frameName)
    if frameName == "MainMenuBar" then
        if type(MultiActionBar_Update) == "function" then
            MultiActionBar_Update()
        end
    elseif frameName == "PetActionBarFrame" then
        if type(PetActionBar_Update) == "function" then
            PetActionBar_Update()
        end
    end
end
-- ========================================================================
-- Сохранение / применение
-- ========================================================================
function NSQC4.MoveSave(frameName)
    if not frameName or frameName == "" then
        Warn("укажи имя фрейма")
        return false
    end
    local frame = _G[frameName]
    if not frame then
        Warn("фрейм '" .. frameName .. "' не найден")
        return false
    end
    EnsureDefault(frameName)
    local pts = CapturePoints(frame)
    if not pts then
        Warn("у фрейма нет точки привязки")
        return false
    end
    local data = db.frames[frameName]
    data.points = pts
    Msg("сохранено " .. frameName .. ": " .. FormatPoints(pts))
    return true
end
function NSQC4.MoveApply(frameName)
    if not frameName or frameName == "" then
        Warn("укажи имя фрейма")
        return false
    end
    local frame = _G[frameName]
    if not frame then
        Warn("фрейм '" .. frameName .. "' не найден")
        return false
    end
    EnsureDefault(frameName)
    local saved = db.frames and db.frames[frameName]
    if not saved or not saved.points or #saved.points == 0 then
        Warn("нет данных для '" .. frameName .. "'")
        return false
    end
    ApplyPoints(frame, saved.points)
    return true
end
local function ApplyDefaultByKey(frameName)
    local frame = _G[frameName]
    local data = db.frames and db.frames[frameName]
    if not frame or not data or not data.defaultPoints then return false end
    return ApplyPoints(frame, data.defaultPoints)
end
-- ========================================================================
-- Планировщик
-- ========================================================================
local scheduler = CreateFrame("Frame")
local queue = {}
local schedulerRunning = false
local function SchedulerOnUpdate(self, elapsed)
    -- После загрузочного экрана elapsed приходит в секунды, и все волны
    -- After() схлопываются в один тик. Ограничиваем шаг, чтобы задержки
    -- реально растягивались во времени.
    if elapsed > 0.1 then
        DBG("clamp elapsed " .. string.format("%.3f", elapsed))
        elapsed = 0.1
    end
    local i = 1
    while i <= #queue do
        local item = queue[i]
        item.left = item.left - elapsed
        if item.left <= 0 then
            table.remove(queue, i)
            item.func()
        else
            i = i + 1
        end
    end
    if #queue == 0 then
        schedulerRunning = false
        self:SetScript("OnUpdate", nil)
    end
end
local function After(delay, func)
    if type(func) ~= "function" then return end
    queue[#queue + 1] = { left = tonumber(delay) or 0, func = func }
    if not schedulerRunning then
        schedulerRunning = true
        scheduler:SetScript("OnUpdate", SchedulerOnUpdate)
    end
end
-- ========================================================================
-- Утилиты
-- ========================================================================
local own = {}
local mainFrame, settingsFrame
local moveOverlay, moveTarget, moveKey, moveWasMovable, moveWasMouse
local RefreshList, StartMoveForFrame, StopMoveMode
local ApplyPositionByKey
local function NameOf(obj)
    if not obj then return "nil" end
    if obj.GetName then
        local n = obj:GetName()
        if n and n ~= "" then return n end
    end
    return "<без имени>"
end
local function NormalizeToFrame(region)
    local guard = 0
    while type(region) == "table" and guard < 32 do
        if region == UIParent or region == WorldFrame then return nil end
        if region.IsObjectType and region:IsObjectType("Frame") then return region end
        region = region.GetParent and region:GetParent() or nil
        guard = guard + 1
    end
    return nil
end
local function IsOwnFrame(obj)
    local guard = 0
    while type(obj) == "table" and guard < 32 do
        if own[obj] then return true end
        obj = obj.GetParent and obj:GetParent() or nil
        guard = guard + 1
    end
    return false
end
local function GetObjectKey(frame)
    if frame and frame.GetName then
        local name = frame:GetName()
        if name and name ~= "" then return name end
    end
    return nil
end
local function GetFrameByKey(key)
    if not key then return nil end
    return NormalizeToFrame(_G[key])
end
local function GetMouseFrame()
    local frame = NormalizeToFrame(GetMouseFocus and GetMouseFocus() or nil)
    if not frame or IsOwnFrame(frame) then return nil end
    return frame
end
local function SortedKeys()
    local keys = {}
    for k in pairs(db.frames) do keys[#keys + 1] = k end
    table.sort(keys)
    return keys
end
-- ========================================================================
-- Применение / ожидание / возврат при показе
-- ========================================================================
local pending = {}
local hooked = {}
local function HookOnShow(frame, key)
    if not frame or hooked[frame] or not frame.HookScript then return end
    hooked[frame] = true
    frame:HookScript("OnShow", function(self)
        if not db.reapplyOnShow then return end
        if self == moveTarget then return end
        local data = db.frames[key]
        if not data or not data.points then return end
        DBG("OnShow " .. key)
        ApplyPositionByKey(key)
        After(0,   function() ApplyPositionByKey(key) end)
        After(0.1, function() ApplyPositionByKey(key) end)
        After(0.5, function() ApplyPositionByKey(key) end)
        After(1.0, function() ApplyPositionByKey(key) end)
    end)
end
ApplyPositionByKey = function(key)
    local data = db.frames[key]
    if not data or not data.points then return true end
    if moveKey and key == moveKey then return true end
    local frame = GetFrameByKey(key)
    if not frame then return false end
    if InCombatLockdown() and frame.IsProtected and frame:IsProtected() then
        return false
    end
    local ok = NSQC4.MoveApply(key)
    if ok then HookOnShow(frame, key) end
    return ok
end
local function ApplyAllSaved()
    DBG("ApplyAllSaved")
    for k in pairs(pending) do pending[k] = nil end
    local left = 0
    for key in pairs(db.frames) do
        if not ApplyPositionByKey(key) then
            pending[key] = true
            left = left + 1
        end
    end
    return left
end
local function RetryPending()
    local left = 0
    for key in pairs(pending) do
        if ApplyPositionByKey(key) then
            pending[key] = nil
        else
            left = left + 1
        end
    end
    if left > 0 then DBG("RetryPending left " .. left) end
    return left
end
local restoreWaves = { 0.5, 2, 5, 10, 20, 30 }
local function ScheduleRestore()
    DBG("ScheduleRestore")
    EnsureAllDefaults()
    ApplyAllSaved()
    for _, delay in ipairs(restoreWaves) do
        After(delay, function()
            EnsureAllDefaults()
            RetryPending()
        end)
    end
end
-- ========================================================================
-- Сохранение / сброс
-- ========================================================================
local function SaveCurrentPosition(frame, key)
    if not frame or not key then return false end
    if not NSQC4.MoveSave(key) then
        Warn("не удалось сохранить " .. key)
        return false
    end
    HookOnShow(frame, key)
    if dbgOn then DbgWatch(key) end
    if RefreshList then RefreshList() end
    return true
end
local function ResetFrameByKey(key)
    local restored = ApplyDefaultByKey(key)
    db.frames[key] = nil
    pending[key] = nil
    CallBlizzardReset(key)
    if RefreshList then RefreshList() end
    if restored then
        Msg("сброшено: " .. key)
    else
        Msg("удалено из списка: " .. key)
    end
end
local function ResetAll()
    local keys = SortedKeys()
    local restored = 0
    for _, key in ipairs(keys) do
        if ApplyDefaultByKey(key) then restored = restored + 1 end
    end
    for _, key in ipairs(keys) do
        CallBlizzardReset(key)
    end
    for k in pairs(db.frames) do db.frames[k] = nil end
    for k in pairs(pending) do pending[k] = nil end
    if RefreshList then RefreshList() end
    Msg("сброшено фреймов: " .. restored .. " из " .. #keys .. ", список очищен")
end
-- ========================================================================
-- Режим перемещения
-- ========================================================================
StopMoveMode = function(quiet)
    if moveOverlay then
        moveOverlay:Hide()
        moveOverlay:EnableMouse(false)
    end
    if moveTarget then
        moveTarget:StopMovingOrSizing()
        if moveWasMovable ~= nil then moveTarget:SetMovable(moveWasMovable) end
        if moveWasMouse ~= nil then moveTarget:EnableMouse(moveWasMouse) end
    end
    moveTarget, moveKey, moveWasMovable, moveWasMouse = nil, nil, nil, nil
    if not quiet then Msg("режим перемещения выключен.") end
end
local function CancelMove()
    local target, key = moveTarget, moveKey
    if target then
        target:StopMovingOrSizing()
        if key and db.frames[key] and db.frames[key].points then
            NSQC4.MoveApply(key)
        else
            ApplyDefaultByKey(key)
        end
    end
    StopMoveMode(true)
    if RefreshList then RefreshList() end
    Msg("перемещение отменено.")
end
local function GetMoveOverlay()
    if moveOverlay then return moveOverlay end
    local ov = CreateFrame("Frame", "NSQC4MoveOverlay", UIParent)
    ov:SetFrameStrata("TOOLTIP")
    ov:SetFrameLevel(10)
    ov:Hide()
    local hl = ov:CreateTexture(nil, "OVERLAY")
    hl:SetAllPoints(ov)
    hl:SetTexture(0.2, 1, 0.2, 0.25)
    local label = ov:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("CENTER", ov, "CENTER", 0, 0)
    ov.label = label
    ov:SetScript("OnMouseDown", function(_, button)
        if not moveTarget then return end
        if button == "LeftButton" then
            if InCombatLockdown() and moveTarget.IsProtected and moveTarget:IsProtected() then
                Warn("защищённый фрейм, в бою двигать нельзя.")
                return
            end
            moveTarget:StartMoving()
        elseif button == "RightButton" then
            CancelMove()
        end
    end)
    ov:SetScript("OnMouseUp", function(_, button)
        if button ~= "LeftButton" or not moveTarget then return end
        moveTarget:StopMovingOrSizing()
        local name = moveKey
        if SaveCurrentPosition(moveTarget, name) then
            Msg("сохранено: " .. name)
        end
        StopMoveMode(true)
    end)
    own[ov] = true
    moveOverlay = ov
    return ov
end
StartMoveForFrame = function(frame)
    frame = NormalizeToFrame(frame)
    if not frame then
        Warn("фрейм не найден.")
        return
    end
    if IsOwnFrame(frame) then
        Warn("окна самого NSQC4 не перемещаем.")
        return
    end
    local key = GetObjectKey(frame)
    if not key then
        Warn("у фрейма нет имени — сохранить некуда.")
        return
    end
    if InCombatLockdown() and frame.IsProtected and frame:IsProtected() then
        Warn("защищённый фрейм, в бою двигать нельзя.")
        return
    end
    StopMoveMode(true)
    EnsureDefault(key)
    if not db.frames[key] then db.frames[key] = {} end
    moveTarget, moveKey = frame, key
    moveWasMovable = frame:IsMovable() and true or false
    moveWasMouse = frame:IsMouseEnabled() and true or false
    frame:SetMovable(true)
    frame:EnableMouse(true)
    local ov = GetMoveOverlay()
    ov:SetParent(frame)
    ov:SetFrameStrata("TOOLTIP")
    ov:SetFrameLevel(10)
    ov:ClearAllPoints()
    ov:SetAllPoints(frame)
    ov.label:SetText(key)
    ov:EnableMouse(true)
    ov:Show()
    if RefreshList then RefreshList() end
    Msg(key .. ": тяни ЛКМ, ПКМ — отмена.")
end
-- ========================================================================
-- Счётчик захвата
-- ========================================================================
local countdownFrame, countdownLeft, countdownAcc, countdownCallback, countdownActive
local function StopCountdown()
    countdownActive = false
    countdownCallback = nil
    if countdownFrame then
        countdownFrame:SetScript("OnUpdate", nil)
        countdownFrame:Hide()
    end
end
local function StartCountdown(callback)
    if not countdownFrame then
        local f = CreateFrame("Frame", "NSQC4MoveCountdown", UIParent)
        f:SetWidth(460)
        f:SetHeight(56)
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 200)
        f:SetFrameStrata("TOOLTIP")
        f:SetBackdrop({
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 16, edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        f.text = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        f.text:SetPoint("TOP", 0, -10)
        f.hint = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        f.hint:SetPoint("TOP", f.text, "BOTTOM", 0, -4)
        own[f] = true
        countdownFrame = f
    end
    StopCountdown()
    local f = countdownFrame
    countdownLeft = math.max(1, math.min(30, math.floor(db.captureDelay or 5)))
    countdownAcc = 0
    countdownCallback = callback
    countdownActive = true
    f.acc = 0
    f.text:SetText("Наведите мышь: " .. countdownLeft)
    f.hint:SetText("Под курсором: —")
    f:Show()
    f:SetScript("OnUpdate", function(self, elapsed)
        self.acc = self.acc + elapsed
        if self.acc >= 0.25 then
            self.acc = 0
            local hover = GetMouseFrame()
            self.hint:SetText("Под курсором: " .. (hover and NameOf(hover) or "—"))
        end
        countdownAcc = countdownAcc + elapsed
        if countdownAcc < 1 then return end
        countdownAcc = countdownAcc - 1
        countdownLeft = countdownLeft - 1
        if countdownLeft > 0 then
            self.text:SetText("Наведите мышь: " .. countdownLeft)
            return
        end
        self:SetScript("OnUpdate", nil)
        countdownActive = false
        local frame = GetMouseFrame()
        local cb = countdownCallback
        countdownCallback = nil
        if frame then
            self.text:SetText("Захвачено: " .. NameOf(frame))
            self.hint:SetText("")
            if cb then cb(frame) end
        else
            self.text:SetText("Фрейм не найден!")
            self.hint:SetText("Курсор был над пустотой или окном NSQC4.")
        end
        After(1.5, function()
            if not countdownActive then countdownFrame:Hide() end
        end)
    end)
end
-- ========================================================================
-- Главное окно
-- ========================================================================
local rows = {}
local ENTRY_H = 26
local LIST_W = 420
local function ScrollWheel(self, delta)
    local child = self:GetScrollChild()
    local maxv = math.max(0, (child and child:GetHeight() or 0) - self:GetHeight())
    local value = math.max(0, math.min(maxv, self:GetVerticalScroll() - delta * ENTRY_H * 3))
    self:SetVerticalScroll(value)
    local bar = _G[self:GetName() .. "ScrollBar"]
    if bar then bar:SetValue(value) end
end
local function GetRow(i)
    if rows[i] then return rows[i] end
    local row = CreateFrame("Frame", nil, mainFrame.list)
    row:SetWidth(LIST_W)
    row:SetHeight(ENTRY_H)
    row:SetPoint("TOPLEFT", 0, -((i - 1) * ENTRY_H))
    row:EnableMouse(true)
    row:EnableMouseWheel(true)
    row:SetScript("OnMouseWheel", function(_, delta)
        ScrollWheel(mainFrame.scroll, delta)
    end)
    local nameLbl = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    nameLbl:SetPoint("LEFT", 5, 0)
    nameLbl:SetWidth(275)
    nameLbl:SetJustifyH("LEFT")
    row.name = nameLbl
    local xBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    xBtn:SetWidth(24)
    xBtn:SetHeight(22)
    xBtn:SetPoint("RIGHT", -5, 0)
    xBtn:SetText("X")
    xBtn:SetScript("OnClick", function(self)
        local key = self:GetParent().key
        if key then ResetFrameByKey(key) end
    end)
    xBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Сбросить позицию")
        GameTooltip:AddLine("Возвращает фрейм в дефолтную привязку и удаляет запись.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    xBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local moveBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    moveBtn:SetWidth(66)
    moveBtn:SetHeight(22)
    moveBtn:SetPoint("RIGHT", xBtn, "LEFT", -5, 0)
    moveBtn:SetText("Двигать")
    moveBtn:SetScript("OnClick", function(self)
        StartMoveForFrame(GetFrameByKey(self:GetParent().key))
    end)
    moveBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Двигать фрейм")
        GameTooltip:AddLine("Тяни ЛКМ, ПКМ — отмена. По отпусканию ЛКМ позиция сохраняется.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    moveBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row.move = moveBtn
    local upBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    upBtn:SetWidth(24)
    upBtn:SetHeight(22)
    upBtn:SetPoint("RIGHT", moveBtn, "LEFT", -5, 0)
    upBtn:SetText("^")
    upBtn:SetScript("OnClick", function(self)
        local base = GetFrameByKey(self:GetParent().key)
        local parent = base and base:GetParent()
        if not parent or parent == UIParent or parent == WorldFrame then
            Warn("у объекта нет подходящего родителя.")
            return
        end
        StartMoveForFrame(parent)
    end)
    upBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Двигать родителя")
        GameTooltip:AddLine("Позволяет двигать родительский контейнер этого фрейма.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    upBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row:SetScript("OnEnter", function(self)
        self.name:SetTextColor(1, 1, 0)
        local key = self.key
        local data = key and db.frames[key]
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Объект: " .. tostring(key), 1, 1, 1)
        if data then
            if data.points then
                GameTooltip:AddLine("Сохранено: " .. FormatPoints(data.points), 0, 1, 0)
            end
            if data.defaultPoints then
                GameTooltip:AddLine("Исходное: " .. FormatPoints(data.defaultPoints), 0.7, 0.7, 1)
            end
        end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function(self)
        self.name:SetTextColor(1, 1, 1)
        GameTooltip:Hide()
    end)
    rows[i] = row
    return row
end
RefreshList = function()
    if not mainFrame or not mainFrame.list then return end
    local keys = SortedKeys()
    for i = 1, #rows do rows[i]:Hide() end
    for i, key in ipairs(keys) do
        local row = GetRow(i)
        local frame = GetFrameByKey(key)
        local data = db.frames[key]
        row.key = key
        row.name:SetText((frame and "|cFFFFFFFF" or "|cFFFF6060") .. key .. "|r"
            .. ((data and data.points) and "" or " |cFFFFFF00*|r"))
        if frame then row.move:Enable() else row.move:Disable() end
        row:Show()
    end
    mainFrame.list:SetHeight(math.max(#keys * ENTRY_H, 10))
    mainFrame.scroll:UpdateScrollChildRect()
    mainFrame.count:SetText("Фреймов: " .. #keys .. "   (* — позиция не сохранена)")
end
NSQC4.FramesMove_RefreshList = function()
    if RefreshList then RefreshList() end
end
local function CreateMainFrame()
    if mainFrame then return mainFrame end
    local f = CreateFrame("Frame", "NSQC4FramesMoveFrame", UIParent)
    f:SetWidth(480)
    f:SetHeight(420)
    f:SetPoint("CENTER")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:SetFrameStrata("DIALOG")
    f:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    f:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then self:StartMoving() end
    end)
    f:SetScript("OnMouseUp", function(self) self:StopMovingOrSizing() end)
    f:Hide()
    own[f] = true
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", 0, -15)
    title:SetText("Перемещение (" .. (UnitName("player") or "?") .. ")")
    local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -5, -5)
    closeBtn:SetScript("OnClick", function() f:Hide() end)
    local settingsBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    settingsBtn:SetWidth(24)
    settingsBtn:SetHeight(24)
    settingsBtn:SetPoint("RIGHT", closeBtn, "LEFT", -5, 0)
    settingsBtn:SetText("*")
    settingsBtn:SetScript("OnClick", function() NSQC4.FramesMove_OpenSettings() end)
    settingsBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Настройки")
        GameTooltip:AddLine("Задержка захвата, возврат позиции при показе фрейма.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    settingsBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local addBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    addBtn:SetWidth(150)
    addBtn:SetHeight(22)
    addBtn:SetPoint("TOPLEFT", 20, -45)
    addBtn:SetText("Добавить фрейм")
    addBtn:SetScript("OnClick", function()
        StartCountdown(function(frame) StartMoveForFrame(frame) end)
    end)
    addBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Добавить фрейм")
        GameTooltip:AddLine("Наведи мышь на нужный фрейм и подожди. После захвата включится режим перемещения.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    addBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local resetBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    resetBtn:SetWidth(130)
    resetBtn:SetHeight(22)
    resetBtn:SetPoint("LEFT", addBtn, "RIGHT", 5, 0)
    resetBtn:SetText("Сбросить всё")
    resetBtn:SetScript("OnClick", function() ResetAll() end)
    resetBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Сбросить всё")
        GameTooltip:AddLine("Возвращает все фреймы в дефолтные привязки и очищает список.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    resetBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.count = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.count:SetPoint("TOPLEFT", 20, -74)
    f.count:SetText("Фреймов: 0")
    local scroll = CreateFrame("ScrollFrame", "NSQC4FramesMoveScroll", f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 20, -92)
    scroll:SetPoint("BOTTOMRIGHT", -40, 20)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", ScrollWheel)
    local child = CreateFrame("Frame", "NSQC4FramesMoveList", scroll)
    child:SetWidth(LIST_W)
    child:SetHeight(10)
    scroll:SetScrollChild(child)
    f.scroll, f.list = scroll, child
    mainFrame = f
    if UISpecialFrames then table.insert(UISpecialFrames, "NSQC4FramesMoveFrame") end
    return f
end
-- ========================================================================
-- Настройки
-- ========================================================================
function NSQC4.FramesMove_OpenSettings()
    if settingsFrame then
        settingsFrame.slider:SetValue(db.captureDelay)
        settingsFrame.label:SetText("Время до захвата: " .. db.captureDelay .. " сек")
        settingsFrame.check:SetChecked(db.reapplyOnShow and true or false)
        settingsFrame.debugCheck:SetChecked(db.debug and true or false)
        settingsFrame:Raise()
        settingsFrame:Show()
        return
    end
    local f = CreateFrame("Frame", "NSQC4FramesMoveSettings", UIParent)
    f:SetWidth(340)
    f:SetHeight(265)
    f:SetPoint("CENTER")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    f:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then self:StartMoving() end
    end)
    f:SetScript("OnMouseUp", function(self) self:StopMovingOrSizing() end)
    own[f] = true
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", 0, -15)
    title:SetText("Настройки: Перемещение")
    local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -5, -5)
    closeBtn:SetScript("OnClick", function() f:Hide() end)
    local lbl = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    lbl:SetPoint("TOPLEFT", 20, -50)
    lbl:SetText("Время до захвата: " .. db.captureDelay .. " сек")
    f.label = lbl
    local slider = CreateFrame("Slider", "NSQC4MoveSettingsSlider", f, "OptionsSliderTemplate")
    slider:SetPoint("TOPLEFT", 25, -85)
    slider:SetWidth(280)
    slider:SetHeight(18)
    slider:SetMinMaxValues(3, 15)
    slider:SetValueStep(1)
    slider:SetValue(db.captureDelay)
    local sname = slider:GetName()
    if _G[sname .. "Text"] then _G[sname .. "Text"]:SetText("Задержка захвата") end
    if _G[sname .. "Low"] then _G[sname .. "Low"]:SetText("3") end
    if _G[sname .. "High"] then _G[sname .. "High"]:SetText("15") end
    slider:SetScript("OnValueChanged", function(_, value)
        lbl:SetText("Время до захвата: " .. math.floor(value) .. " сек")
    end)
    f.slider = slider
    local check = CreateFrame("CheckButton", "NSQC4MoveGuardCheck", f, "UICheckButtonTemplate")
    check:SetWidth(24)
    check:SetHeight(24)
    check:SetPoint("TOPLEFT", 20, -130)
    check:SetChecked(db.reapplyOnShow and true or false)
    check:SetScript("OnClick", function(self)
        db.reapplyOnShow = self:GetChecked() and true or false
    end)
    f.check = check
    local checkLbl = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    checkLbl:SetPoint("LEFT", check, "RIGHT", 6, 0)
    checkLbl:SetWidth(270)
    checkLbl:SetJustifyH("LEFT")
    checkLbl:SetText("Возвращать позицию при показе фрейма")
    local debugCheck = CreateFrame("CheckButton", "NSQC4MoveDebugCheck", f, "UICheckButtonTemplate")
    debugCheck:SetWidth(24)
    debugCheck:SetHeight(24)
    debugCheck:SetPoint("TOPLEFT", 20, -160)
    debugCheck:SetChecked(db.debug and true or false)
    debugCheck:SetScript("OnClick", function(self)
        DbgSetEnabled(self:GetChecked() and true or false)
    end)
    f.debugCheck = debugCheck
    local debugLbl = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    debugLbl:SetPoint("LEFT", debugCheck, "RIGHT", 6, 0)
    debugLbl:SetWidth(270)
    debugLbl:SetJustifyH("LEFT")
    debugLbl:SetText("Отладка: лог привязок (/nsdbg)")
    local saveBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    saveBtn:SetWidth(110)
    saveBtn:SetHeight(22)
    saveBtn:SetPoint("BOTTOM", 0, 15)
    saveBtn:SetText("Сохранить")
    saveBtn:SetScript("OnClick", function()
        db.captureDelay = math.max(3, math.min(15, math.floor(slider:GetValue())))
        Msg("задержка захвата: " .. db.captureDelay .. " сек")
        f:Hide()
    end)
    settingsFrame = f
    if UISpecialFrames then table.insert(UISpecialFrames, "NSQC4FramesMoveSettings") end
    f:Raise()
    f:Show()
end
-- ========================================================================
-- Диспетчер команд
-- ========================================================================
NSQC4._FramesMoveDispatch = function(msg)
    local raw = (msg or ""):match("^%s*(.-)%s*$")
    local cmd, arg = raw:match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()
    arg = arg or ""
    if cmd == "" then
        local f = CreateMainFrame()
        if f:IsShown() then
            f:Hide()
        else
            f:Raise()
            f:Show()
            RefreshList()
        end
    elseif cmd == "add" then
        StartCountdown(function(frame) StartMoveForFrame(frame) end)
    elseif cmd == "move" then
        StartMoveForFrame(_G[arg])
    elseif cmd == "stop" then
        StopCountdown()
        StopMoveMode()
    elseif cmd == "apply" or cmd == "applynow" then
        Msg("позиции применены, не найдено: " .. ApplyAllSaved())
    elseif cmd == "reset" then
        if arg ~= "" then ResetFrameByKey(arg) else ResetAll() end
    elseif cmd == "delay" then
        db.captureDelay = math.max(3, math.min(15, math.floor(tonumber(arg) or 5)))
        Msg("задержка захвата: " .. db.captureDelay .. " сек")
    elseif cmd == "guard" then
        if arg == "on" then
            db.reapplyOnShow = true
        elseif arg == "off" then
            db.reapplyOnShow = false
        else
            db.reapplyOnShow = not db.reapplyOnShow
        end
        Msg("возврат при показе: " .. (db.reapplyOnShow and "вкл" or "выкл"))
    elseif cmd == "dbg" or cmd == "debug" then
        DbgCommand(arg)
    else
        print("|cFF66CCFF[FCMOVE]|r /nsfcm — окно, add — захват мышью")
        print("|cFF66CCFF[FCMOVE]|r move <Имя> | stop | apply | reset [Имя]")
        print("|cFF66CCFF[FCMOVE]|r delay <3-15> | guard on/off")
        print("|cFF66CCFF[FCMOVE]|r dbg on/off | dbg [n] | dbg clear | dbg watch <Имя>")
    end
end
if NSQC4.SlashPanel_RegisterButton then
    NSQC4.SlashPanel_RegisterButton("M", "/ns_fcmove", "Перемещение фреймов", function()
        SlashCmdList["NS_FCMOVE"]("")
    end)
end
-- ========================================================================
-- Восстановление при входе + смена локации + смена масштаба/разрешения
-- ========================================================================
local restoreFrame = CreateFrame("Frame")
restoreFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
restoreFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
restoreFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
restoreFrame:RegisterEvent("ZONE_CHANGED")
restoreFrame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_ENTERING_WORLD" then
        ScheduleRestore()
    elseif event == "ZONE_CHANGED_NEW_AREA" or event == "ZONE_CHANGED" then
        -- Смена локации: Blizzard/аддоны могут перепривязывать фреймы
        -- асинхронно после загрузки зоны. Подстраховываемся волнами.
        DBG("zone waves " .. event)
        After(0.2, function() EnsureAllDefaults(); ApplyAllSaved() end)
        After(1.0, function() EnsureAllDefaults(); RetryPending() end)
        After(2.5, function() EnsureAllDefaults(); RetryPending() end)
        After(5.0, function() EnsureAllDefaults(); RetryPending() end)
    else
        EnsureAllDefaults()
        RetryPending()
    end
end)
local watchAcc, lastScale, lastW, lastH = 0, nil, nil, nil
restoreFrame:SetScript("OnUpdate", function(_, elapsed)
    watchAcc = watchAcc + elapsed
    if watchAcc < 0.5 then return end
    watchAcc = 0
    local scale = UIParent:GetEffectiveScale()
    local w, h = GetScreenWidth(), GetScreenHeight()
    if lastScale and (math.abs(scale - lastScale) > 0.0001 or w ~= lastW or h ~= lastH) then
        DBG("scale/size changed")
        After(0.2, ApplyAllSaved)
    end
    lastScale, lastW, lastH = scale, w, h
end)
ScheduleRestore()
-- ========================================================================
-- Страж привязки. Каждый кадр сверяем точки с сохранёнными.
-- Blizzard ДОБАВЛЯЕТ свой якорь, не очищая точки:
--   PetActionBarFrame.lua:71 (SetPoint на 77/89/93)
--   UIParent.lua:1861 внутри UIParentManageFramePositions
-- От этого n растёт 1 -> 2 и позицию задаёт чужой TOPLEFT->MainMenuBar.
-- Сравнение дешёвое; ApplyPoints зовём только при расхождении.
-- Проверка каждый кадр, а не по таймеру: правка происходит в том же кадре,
-- до отрисовки, окна неверной позиции не существует.
-- ========================================================================
local ANCHOR_EPS = 0.5
local function PointsMatchSaved(frame, pts)
    local n = frame.GetNumPoints and frame:GetNumPoints() or 0
    if n ~= #pts then return false end
    for i = 1, n do
        local point, relativeTo, relativePoint, x, y = frame:GetPoint(i)
        local p = pts[i]
        if not point or point ~= p.point then return false end
        if (relativePoint or "CENTER") ~= (p.relativePoint or "CENTER") then return false end
        local relSaved = (p.relativeTo and _G[p.relativeTo]) or UIParent
        local relNow = relativeTo or UIParent
        if relSaved ~= relNow then return false end
        if math.abs((x or 0) - (p.x or 0)) > ANCHOR_EPS then return false end
        if math.abs((y or 0) - (p.y or 0)) > ANCHOR_EPS then return false end
    end
    return true
end
local anchorFixing = false
local function FixAnchors()
    if anchorFixing then return end
    anchorFixing = true
    for key, data in pairs(db.frames) do
        if key ~= moveKey and data.points and #data.points > 0 then
            local frame = GetFrameByKey(key)
            if frame and not PointsMatchSaved(frame, data.points) then
                if dbgOn then
                    local t = GetTime()
                    if not dbgLastFix[key] or (t - dbgLastFix[key]) > 0.5 then
                        dbgLastFix[key] = t
                        DBG("FIX " .. key .. " " .. DbgPoints(frame))
                    end
                end
                ApplyPositionByKey(key)
            end
        end
    end
    anchorFixing = false
end
local anchorGuard = CreateFrame("Frame")
anchorGuard:SetScript("OnUpdate", FixAnchors)
if type(UIParent_ManageFramePositions) == "function" then
    hooksecurefunc("UIParent_ManageFramePositions", FixAnchors)
end
if db.debug then DbgSetEnabled(true, true) end
NSQC4.SetModuleMeta("ui_frames_move", {
    label   = "Перемещение",
    tooltip = "Перемещение любых фреймов. /ns_fcmove.",
    order   = 300,
})
end)