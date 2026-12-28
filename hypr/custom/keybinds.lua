-- User keybindings adapted for Programmer Dvorak (dvp) + end4-pC

--##! end4-pC Shell
hl.bind("SUPER + Escape", hl.dsp.global("quickshell:settingsToggle"), { description = "Shell: Toggle settings" })
hl.bind("CTRL + SUPER + ALT + Slash", hl.dsp.exec_cmd("xdg-open ~/.config/hypr/custom/keybinds.lua"), { description = "Edit user keybinds" })

--##! Personal App & Window Binds
-- Keep SUPER+BackSpace as close window alongside SUPER+Q
hl.bind("SUPER + BackSpace", hl.dsp.window.close(), { description = "Window: Close" })
hl.bind("SUPER + Z", hl.dsp.exit(), { description = "Session: Exit Hyprland" })
hl.bind("SUPER + R", hl.dsp.exec_cmd(fileManager), { description = "App: File manager" })
hl.bind("SUPER + Space", hl.dsp.window.float({ action = "toggle" }), { description = "Window: Float/Tile" })

-- Reclaim SUPER+B (browser) and SUPER+O (okular) from duplicate sidebarLeftToggle (SUPER+A still toggles left sidebar)
hl.unbind("SUPER + B")
hl.bind("SUPER + B", hl.dsp.exec_cmd(browser), { description = "App: Browser" })

hl.unbind("SUPER + O")
hl.bind("SUPER + O", hl.dsp.exec_cmd(okular), { description = "App: Okular" })

-- Reclaim SUPER+P for pseudotile (move pin to SUPER+ALT+P)
hl.unbind("SUPER + P")
hl.bind("SUPER + P", hl.dsp.window.pseudo(), { description = "Window: Pseudo" })
hl.bind("SUPER + ALT + P", hl.dsp.window.pin(), { description = "Window: Pin" })

-- Reclaim SUPER+H/J/K/L for vim directional focus; move displaced shell binds to SUPER+ALT+{B,K,L}
hl.unbind("SUPER + J")
hl.unbind("SUPER + K")
hl.unbind("SUPER + L")

hl.bind("SUPER + H", hl.dsp.focus({ direction = "left" }), { description = "Window: Focus left" })
hl.bind("SUPER + J", hl.dsp.focus({ direction = "down" }), { description = "Window: Focus down" })
hl.bind("SUPER + K", hl.dsp.focus({ direction = "up" }), { description = "Window: Focus up" })
hl.bind("SUPER + L", hl.dsp.focus({ direction = "right" }), { description = "Window: Focus right" })

hl.bind("SUPER + ALT + J", hl.dsp.layout("togglesplit"), { description = "Window: Toggle split" })
hl.bind("SUPER + ALT + B", hl.dsp.global("quickshell:barToggle"), { description = "Shell: Toggle bar" })
hl.bind("SUPER + ALT + K", hl.dsp.global("quickshell:oskToggle"), { description = "Shell: Toggle on-screen keyboard" })
hl.bind("SUPER + ALT + L", hl.dsp.exec_cmd("loginctl lock-session"), { description = "Session: Lock" })

-- Keep Print as region screenshot (matching previous setup; CTRL+Print remains fullscreen)
hl.unbind("Print")
hl.bind("Print", hl.dsp.global("quickshell:regionScreenshot"), { description = "Utilities: Region screenshot" })
hl.bind("Print", hl.dsp.exec_cmd("qs -c $qsConfig ipc call TEST_ALIVE || pidof slurp || hyprshot -m region --clipboard-only --notify"))

--##! Programmer Dvorak (dvp) Workspace Scancodes
-- Clear illogical-impulse's QWERTY top-row scancode binds (code:10..19) first
for _, code in ipairs({ 10, 11, 12, 13, 14, 15, 16, 17, 18, 19 }) do
    hl.unbind("SUPER + code:" .. code)
end

-- Map DVP shifted number positions (7 5 3 1 9 0 2 4 6 8) to workspaces 1..10
local workspaceCodes = {
    [1] = 14,
    [2] = 17,
    [3] = 13,
    [4] = 18,
    [5] = 12,
    [6] = 19,
    [7] = 11,
    [8] = 20,
    [9] = 15,
    [10] = 16,
}

for i = 1, 10 do
    local code = workspaceCodes[i]
    hl.bind("SUPER + code:" .. code, function()
        hl.dispatch(hl.dsp.focus({ workspace = workspace_in_group(i) }))
    end, { description = "Workspace: Focus " .. i })

    hl.bind("SUPER + CTRL + code:" .. code, function()
        hl.dispatch(hl.dsp.window.move({ workspace = workspace_in_group(i) }))
    end, { description = "Window: Move to workspace " .. i })

    hl.bind("SUPER + ALT + code:" .. code, function()
        hl.dispatch(hl.dsp.window.move({ workspace = workspace_in_group(i), follow = false }))
    end, { description = "Window: Send to workspace " .. i })
end

--##! Extended Display, Win+P Project Switcher & Native Clamshell Mode
hl.bind("SUPER + ALT + D", hl.dsp.global("quickshell:displayProjectToggle"),
    { description = "Display: Win+P Project switcher" })
hl.bind("XF86Display", hl.dsp.global("quickshell:displayProjectToggle"),
    { description = "Display: Win+P Project switcher" })
hl.bind("SUPER + SHIFT + D", hl.dsp.global("quickshell:displaysDashboardOpen"),
    { description = "Display: Open Displays dashboard" })

hl.bind("switch:on:Lid Switch",
    hl.dsp.exec_cmd("~/.config/hypr/custom/scripts/lid_clamshell.sh close"),
    { locked = true, description = "Display: Clamshell close -> External monitor only" })
hl.bind("switch:off:Lid Switch",
    hl.dsp.exec_cmd("~/.config/hypr/custom/scripts/lid_clamshell.sh open"),
    { locked = true, description = "Display: Clamshell open -> Restore laptop screen" })

-- Budgy speaks plain US, so symbol binds match its digits. The laptop still uses the scancode binds above.
for i = 1, 10 do
    hl.bind("SUPER + CTRL + " .. (i % 10), function()
        hl.dispatch(hl.dsp.window.move({ workspace = workspace_in_group(i) }))
    end, { description = "Window: Move to workspace " .. i })
end

hl.bind("SUPER + SHIFT + Tab",
    hl.dsp.exec_cmd("qs -c end4-pC ipc call search toggle || pkill fuzzel || fuzzel"),
    { description = "App: Search" })

hl.bind("SUPER + ALT + Q",
    hl.dsp.exec_cmd(os.getenv("HOME") .. "/.local/bin/qwen-tutor"),
    { description = "AI: Toggle Qwen Tutor" })

for index, key in ipairs({ "F17", "F18", "F19", "F20" }) do
    hl.bind("CTRL + ALT + SHIFT + " .. key,
        hl.dsp.exec_cmd(os.getenv("HOME") .. "/.local/bin/budgy-layer " .. (index - 1)),
        { description = "Budgy: Announce layer " .. (index - 1) })
end
