-- User general/input overrides (Programmer Dvorak + Caps/Ctrl & Alt/Super swaps)

hl.config({
    general = {
        gaps_in = 3,
        gaps_out = 3,
        border_size = 2,
    },

    decoration = {
        glow = {
            enabled = true,
            range = 14,
            render_power = 3,
        },
    },

    dwindle = {
        preserve_split = true,
    },

    master = {
        new_status = "master",
    },

    input = {
        kb_layout = "us",
        kb_variant = "dvp",
        kb_model = "",
        kb_options = "ctrl:swapcaps,altwin:swap_alt_win",
        kb_rules = "",

        numlock_by_default = true,
        follow_mouse = 1,
        sensitivity = 0,

        touchpad = {
            natural_scroll = true,
            tap_to_click = true,
            disable_while_typing = true,
        },
    },
})

-- Slow rhythmic ease-in-out bezier sweep around active window borders & glow
hl.curve("borderRhythm", { type = "bezier", points = { { 0.65, 0.05 }, { 0.36, 1 } } })
hl.animation({ leaf = "borderangle", enabled = true, speed = 80, bezier = "borderRhythm", style = "loop" })
hl.animation({ leaf = "glowangle", enabled = true, speed = 80, bezier = "borderRhythm", style = "loop" })
