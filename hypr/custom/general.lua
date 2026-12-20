-- User general/input overrides (Programmer Dvorak + Caps/Ctrl & Alt/Super swaps)

hl.config({
    general = {
        gaps_in = 3,
        gaps_out = 3,
        border_size = 1,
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
