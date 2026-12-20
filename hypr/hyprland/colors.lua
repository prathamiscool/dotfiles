hl.config({
    general = {
        col = {
            active_border = {
                colors = {
                    "rgba(c4a7e7FF)",
                    "rgba(9ccfd8FF)",
                    "rgba(4c425eCC)",
                    "rgba(c4a7e7FF)",
                },
                angle = 0,
            },
            inactive_border = "rgba(1f1d2e44)",
        },
    },
    decoration = {
        glow = {
            color = {
                colors = {
                    "rgba(c4a7e788)",
                    "rgba(9ccfd888)",
                    "rgba(c4a7e788)",
                },
                angle = 0,
            },
            color_inactive = "rgba(1f1d2e00)",
        },
    },
    misc = {
        background_color = "rgba(191724FF)",
    },
})

hl.window_rule({
    match        = { pin = 1 },
    border_color = "rgba(c4a7e7AA) rgba(c4a7e777)",
})
