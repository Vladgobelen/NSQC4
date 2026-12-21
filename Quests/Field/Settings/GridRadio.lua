-- ============================================================================
-- NSQC4 / Quests / Field / Settings / GridRadio
-- Один раздел окна настроек: радиогруппа видимости сетки клеток.
--
-- Порядок в окне — по индексу (после Settings/Radio.lua 4..6):
--   7) Лейбл «Сетка клеток:» (CENTER)
--   8) RadioGroup «gridVisibility» (CENTER, HORIZONTAL):
--        1 — Показывать сетку (borderless = false)
--        2 — Не показывать (borderless = true)
--
-- Значение синхронизируется с field:IsBorderless() / field:SetBorderless().
-- ============================================================================

NSQC4.RegisterModule("quests", function()
    local W     = NSQC4.FieldWindow
    local field = NSQC4.Field
    if not W or not field then return end

    local function GetMode()
        if field.IsBorderless and field:IsBorderless() then
            return 2
        end
        return 1
    end

    local function SetMode(value)
        if field.SetBorderless then
            field:SetBorderless(value == 2)
        end
    end

    local function Sync()
        if not W["settings"] then return end

        if W.EnsureRadioGroup then
            W:EnsureRadioGroup("settings", "gridVisibility")
        end
        if W.LayoutWindow then
            W:LayoutWindow("settings")
        end

        W:SetRadioValue("settings", "gridVisibility", GetMode())
    end

    -- 7) Подпись
    W:RegisterLabel("settings", 7, "Сетка клеток:", nil, { align = "CENTER" })

    -- 8) Радиогруппа — два значения, текст в tooltip
    W:RegisterRadioGroup(
        "settings", 8,
        "gridVisibility",
        {
            { value = 1, tooltip = "Показывать сетку" },
            { value = 2, tooltip = "Не показывать" },
        },
        SetMode,
        { align = "CENTER", direction = "HORIZONTAL" }
    )

    -- Если окно уже создано — синхронизировать сразу.
    if W["settings"] then Sync() end

    -- Иначе — отложить до создания окна.
    if W.RegisterOnShow then
        W:RegisterOnShow("settings", Sync)
    end
end, 591)
