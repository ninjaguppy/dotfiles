-- Look and feel configuration

hl.config({
    general = {
        gaps_in = 5,
        gaps_out = 10,
        border_size = 3,
        extend_border_grab_area = 10,
        resize_on_border = true,
        col = {
            active_border = MODE_COLOR_MAIN,
            inactive_border = MODE_COLOR_INACTIVE,
        },
    },
    group = {
        -- New windows open as normal tiles, never inside the focused group.
        -- Only alt-, makes a group (AeroSpace accordion).
        auto_group = false,
        col = {
            border_active = CACHYLBLUE,
            border_inactive = CACHYGRAY,
            border_locked_active = CACHYDBLUE,
            border_locked_inactive = CACHYGRAY,
        },
        groupbar = {
            col = {
                active = CACHYLGREEN,
                inactive = CACHYGRAY,
                locked_active = CACHYDBLUE,
                locked_inactive = CACHYGRAY,
            },
        },
    },
    decoration = {
        dim_special = 0.3,
        rounding = 10,
        active_opacity = 0.95,
        inactive_opacity = 0.85,
        fullscreen_opacity = 1,
        blur = {
            size = 5,
            passes = 4,
            special = true,
        },
    },
})
