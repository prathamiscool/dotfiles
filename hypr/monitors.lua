-- Place HDMI-A-1 (Sony TV) to the left of eDP-1 (laptop screen)
hl.monitor({
    output = "eDP-1",
    mode = "preferred",
    position = "0x0",
    scale = 1,
})

hl.monitor({
    output = "HDMI-A-1",
    mode = "preferred",
    position = "auto-left",
    scale = 1,
})
