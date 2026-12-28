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

        numlock_by_default = false,
        follow_mouse = 1,
        sensitivity = 0,

        touchpad = {
            natural_scroll = true,
            tap_to_click = true,
            disable_while_typing = true,
        },
    },
})

-- Budgy's firmware emits QWERTY symbols and real Super chords. Keep all four
-- keyboard interfaces independent of the laptop's Programmer Dvorak mapping.
-- These device configs are also applied when the pad reconnects.
for _, name in ipairs({
    "keyboarddweebs-budgy",
    "keyboarddweebs-budgy-keyboard",
    "keyboarddweebs-budgy-system-control",
    "keyboarddweebs-budgy-consumer-control",
}) do
    hl.device({
        name = name,
        kb_layout = "us",
        kb_variant = "",
        kb_options = "",
    })
end
