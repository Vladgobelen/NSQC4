-- ============================================================================
-- NSQC4 / Quests / Field / Const
-- Одна логика: константы поля. Никаких функций.
-- ============================================================================

NSQC4.RegisterModule("quests", function()

    NSQC4.QuestsFieldConst = {
        COLS           = 10,
        ROWS           = 10,
        CELL_GAP       = 0,
        GRID_PADDING   = 40,
        DEFAULT_CELL   = 32,
        MIN_CELL       = 10,
        MAX_CELL       = 128,
        SAVE_KEY       = "questsField",
        SCREEN_PERCENT = 0.9,

        PANEL_FIRST_CELL = {
            TOP    = 91,
            RIGHT  = 100,
            LEFT   = 91,
            BOTTOM = 1,
        },

        PANEL_STEP = {
            TOP    =  1,
            RIGHT  = -10,
            LEFT   = -10,
            BOTTOM =  1,
        },
    }

end, 160)
