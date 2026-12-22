pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs
import qs.modules.common
import qs.services

/**
 * Manages extended monitors, Win+P projection modes, arrangement directions,
 * resolution/scale/rotation/VRR persistence (monitors.lua), clamshell state,
 * monitor identification overlay, and window/workspace routing across displays.
 */
Singleton {
    id: root

    property var allMonitors: []
    property bool drmExternalConnected: false
    property bool identifying: false

    readonly property bool hasExternalMonitor: drmExternalConnected || externalMonitors.length > 0

    readonly property var internalMonitor: {
        for (let i = 0; i < allMonitors.length; i++) {
            if ((allMonitors[i].name ?? "").startsWith("eDP-")) return allMonitors[i];
        }
        return allMonitors.length > 0 ? allMonitors[0] : null;
    }

    readonly property var externalMonitors: {
        const res = [];
        for (let i = 0; i < allMonitors.length; i++) {
            const m = allMonitors[i];
            if (!(m.name ?? "").startsWith("eDP-")) res.push(m);
        }
        return res;
    }

    readonly property var primaryExternal: externalMonitors.length > 0 ? externalMonitors[0] : null
    readonly property var activeMonitors: allMonitors.filter(m => !m.disabled)

    readonly property string projectionMode: {
        const intMon = internalMonitor;
        const extMon = primaryExternal;
        if (!extMon) return "internal";
        if ((extMon.mirrorOf ?? "none") !== "none" || (intMon?.mirrorOf ?? "none") !== "none") return "mirror";
        const intActive = intMon ? !intMon.disabled : false;
        const extActive = extMon ? !extMon.disabled : false;
        if (!intActive && extActive) return "external";
        if (intActive && !extActive) return "internal";
        return "extend";
    }

    readonly property string statePath: `${Directories.state}/user/displays_state.json`.replace(/^file:\/\//, "")
    readonly property string monitorsLuaPath: `${Quickshell.env("HOME")}/.config/hypr/monitors.lua`

    function refresh() {
        if (WM.compositor !== "hyprland") return;
        monProc.running = false;
        monProc.running = true;
        drmProc.running = false;
        drmProc.running = true;
    }

    function identify() {
        root.identifying = true;
        identifyTimer.restart();
    }

    Timer {
        id: identifyTimer
        interval: 2600
        repeat: false
        onTriggered: root.identifying = false
    }

    Timer {
        id: pollTimer
        interval: (GlobalStates.settingsOpen || GlobalStates.displayProjectOpen) ? 2500 : 12000
        repeat: true
        running: WM.compositor === "hyprland"
        onTriggered: root.refresh()
    }

    Component.onCompleted: root.refresh()

    Connections {
        target: Hyprland
        enabled: WM.compositor === "hyprland"
        function onRawEvent(event) {
            const n = event.name ?? "";
            if (n.startsWith("monitor") || n === "focusedmon" || n === "configreloaded") {
                refreshDebounce.restart();
            }
            if (n === "monitorremoved" || n === "monitorremovedv2") {
                unplugRecovery.restart();
            }
        }
    }

    // Restore the laptop panel if an external-only projection loses its output.
    // This is a live fallback and does not rewrite the dashboard's saved layout.
    Timer {
        id: unplugRecovery
        interval: 500
        repeat: false
        onTriggered: {
            const intMon = root.internalMonitor;
            // Hyprland can report monitor removal while a projection change is
            // disabling an output. Keep external-only layouts intact whenever
            // any external monitor is still active; recover only after the last
            // external output has actually disappeared.
            if (!intMon || root.activeMonitors.some(m => !(m.name ?? "").startsWith("eDP-"))) return;
            root._runCmd(["hyprctl", "keyword", "monitor", `${intMon.name},preferred,auto,1`]);
            root.refresh();
        }
    }

    Timer {
        id: refreshDebounce
        interval: 120
        repeat: false
        onTriggered: root.refresh()
    }

    Process {
        id: monProc
        command: ["hyprctl", "monitors", "all", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const parsed = JSON.parse(text);
                    if (Array.isArray(parsed)) {
                        parsed.sort((a, b) => {
                            const ae = (a.name ?? "").startsWith("eDP-") ? 0 : 1;
                            const be = (b.name ?? "").startsWith("eDP-") ? 0 : 1;
                            if (ae !== be) return ae - be;
                            return (a.id ?? 0) - (b.id ?? 0);
                        });
                        root.allMonitors = parsed;
                    }
                } catch (e) {
                    console.warn("[Displays] Failed parsing monitors:", e);
                }
            }
        }
    }

    Process {
        id: drmProc
        command: ["bash", "-c", "for f in /sys/class/drm/card*-*/status; do case \"$f\" in *eDP-*) continue;; esac; [ \"$(cat \"$f\" 2>/dev/null)\" = connected ] && { echo 1; exit 0; }; done; echo 0"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.drmExternalConnected = text.trim() === "1";
            }
        }
    }

    Process {
        id: execProc
        property var queue: []
        onExited: {
            if (queue.length > 0) {
                const next = queue.shift();
                execProc.command = next;
                execProc.running = true;
            } else {
                HyprlandData.updateAll();
                refreshDebounce.restart();
            }
        }
    }

    function _runCmd(cmdArray) {
        if (execProc.running) {
            execProc.queue.push(cmdArray);
        } else {
            execProc.command = cmdArray;
            execProc.running = true;
        }
    }

    function _runBatch(batchCommands) {
        if (!batchCommands || batchCommands.length === 0) return;
        _runCmd(["hyprctl", "--batch", batchCommands.join(" ; ")]);
    }

    function logicalWidth(mon) {
        if (!mon) return 1920;
        const t = mon.transform ?? 0;
        const rot = (t === 1 || t === 3 || t === 5 || t === 7);
        const w = rot ? (mon.height ?? 1080) : (mon.width ?? 1920);
        return Math.round(w / Math.max(0.5, mon.scale ?? 1));
    }

    function logicalHeight(mon) {
        if (!mon) return 1080;
        const t = mon.transform ?? 0;
        const rot = (t === 1 || t === 3 || t === 5 || t === 7);
        const h = rot ? (mon.width ?? 1920) : (mon.height ?? 1080);
        return Math.round(h / Math.max(0.5, mon.scale ?? 1));
    }

    function modeStringFor(mon) {
        if (!mon || !mon.width || !mon.height) return "preferred";
        const hz = (mon.refreshRate ?? 60).toFixed(2);
        return `${mon.width}x${mon.height}@${hz}`;
    }

    function specFor(mon, x, y, mirrorOf) {
        const mode = modeStringFor(mon);
        const scale = (mon?.scale ?? 1);
        let s = `${mode},${Math.round(x)}x${Math.round(y)},${scale}`;
        if ((mon?.transform ?? 0) !== 0) s += `,transform,${mon.transform}`;
        if (mon?.vrr) s += `,vrr,1`;
        if (mirrorOf && mirrorOf !== "none") s += `,mirror,${mirrorOf}`;
        return s;
    }

    function _persistLayout(monitorEntries) {
        // monitorEntries: [{ name, enabled, mode, pos, scale, transform, vrr, mirrorOf }]
        const stateObj = { monitors: {} };
        const luaLines = [
            "-- Auto-managed by Displays service (end4-pC)",
        ];

        for (let i = 0; i < monitorEntries.length; i++) {
            const e = monitorEntries[i];
            if (!e.name) continue;
            let spec = `${e.mode},${e.pos},${e.scale}`;
            if ((e.transform ?? 0) !== 0) spec += `,transform,${e.transform}`;
            if (e.vrr) spec += `,vrr,1`;
            if (e.mirrorOf && e.mirrorOf !== "none") spec += `,mirror,${e.mirrorOf}`;

            stateObj.monitors[e.name] = { enabled: !!e.enabled, spec: spec };

            if (!e.enabled) {
                luaLines.push(`hl.monitor({ output = "${e.name}", disabled = true })`);
            } else {
                luaLines.push(`hl.monitor({`);
                luaLines.push(`    output = "${e.name}",`);
                luaLines.push(`    mode = "${e.mode}",`);
                luaLines.push(`    position = "${e.pos}",`);
                luaLines.push(`    scale = ${e.scale},`);
                if ((e.transform ?? 0) !== 0) luaLines.push(`    transform = ${e.transform},`);
                if (e.vrr) luaLines.push(`    vrr = true,`);
                if (e.mirrorOf && e.mirrorOf !== "none") luaLines.push(`    mirror = "${e.mirrorOf}",`);
                luaLines.push(`})`);
            }
        }

        const luaBody = luaLines.join("\n") + "\n";
        const jsonBody = JSON.stringify(stateObj, null, 2) + "\n";
        const pyScript = [
            "python3", "-c",
            "import sys, os; os.makedirs(os.path.dirname(sys.argv[2]), exist_ok=True); open(sys.argv[1],'w').write(sys.argv[3]); open(sys.argv[2],'w').write(sys.argv[4])",
            root.monitorsLuaPath, root.statePath, luaBody, jsonBody
        ];
        _runCmd(pyScript);
    }

    function _entriesFromMonitors(overrides) {
        // overrides: { [name]: { enabled, mode, x, y, scale, transform, vrr, mirrorOf } }
        const list = [];
        for (let i = 0; i < allMonitors.length; i++) {
            const m = allMonitors[i];
            const ov = overrides[m.name] ?? {};
            const x = ov.x !== undefined ? ov.x : (m.x ?? 0);
            const y = ov.y !== undefined ? ov.y : (m.y ?? 0);
            list.push({
                name: m.name,
                enabled: ov.enabled !== undefined ? ov.enabled : !m.disabled,
                mode: ov.mode ?? modeStringFor(m),
                pos: `${Math.round(x)}x${Math.round(y)}`,
                scale: ov.scale !== undefined ? ov.scale : (m.scale ?? 1),
                transform: ov.transform !== undefined ? ov.transform : (m.transform ?? 0),
                vrr: ov.vrr !== undefined ? ov.vrr : !!m.vrr,
                mirrorOf: ov.mirrorOf !== undefined ? ov.mirrorOf : (m.mirrorOf ?? "none")
            });
        }
        return list;
    }

    function _applyEntries(entries, focusMonName) {
        const batch = [];
        for (let i = 0; i < entries.length; i++) {
            const e = entries[i];
            if (!e.enabled) {
                batch.push(`keyword monitor ${e.name},disable`);
            } else {
                let s = `${e.mode},${e.pos},${e.scale}`;
                if ((e.transform ?? 0) !== 0) s += `,transform,${e.transform}`;
                if (e.vrr) s += `,vrr,1`;
                if (e.mirrorOf && e.mirrorOf !== "none") s += `,mirror,${e.mirrorOf}`;
                batch.push(`keyword monitor ${e.name},${s}`);
            }
        }
        if (focusMonName) {
            batch.push(`dispatch focusmonitor ${focusMonName}`);
        }
        _runBatch(batch);
        _persistLayout(entries);
    }

    function _computeRelativeXY(anchorMon, movedMon, direction, alignment) {
        const aw = logicalWidth(anchorMon);
        const ah = logicalHeight(anchorMon);
        const mw = logicalWidth(movedMon);
        const mh = logicalHeight(movedMon);
        let x = 0, y = 0;
        if (direction === "left") {
            x = -mw;
            y = alignment === "center" ? Math.round((ah - mh) / 2) : (alignment === "end" ? ah - mh : 0);
        } else if (direction === "right") {
            x = aw;
            y = alignment === "center" ? Math.round((ah - mh) / 2) : (alignment === "end" ? ah - mh : 0);
        } else if (direction === "above") {
            y = -mh;
            x = alignment === "center" ? Math.round((aw - mw) / 2) : (alignment === "end" ? aw - mw : 0);
        } else { // "below"
            y = ah;
            x = alignment === "center" ? Math.round((aw - mw) / 2) : (alignment === "end" ? aw - mw : 0);
        }
        return { x: x, y: y };
    }

    function setProjection(mode) {
        const intMon = internalMonitor;
        const extMon = primaryExternal;
        if (!intMon) return;

        if (mode === "internal" || !extMon) {
            const ov = {};
            ov[intMon.name] = { enabled: true, x: 0, y: 0, mirrorOf: "none" };
            if (extMon) ov[extMon.name] = { enabled: false, mirrorOf: "none" };
            _applyEntries(_entriesFromMonitors(ov), intMon.name);
        } else if (mode === "external") {
            const ov = {};
            ov[extMon.name] = { enabled: true, x: 0, y: 0, mirrorOf: "none" };
            ov[intMon.name] = { enabled: false, mirrorOf: "none" };
            _applyEntries(_entriesFromMonitors(ov), extMon.name);
        } else if (mode === "mirror") {
            const ov = {};
            ov[intMon.name] = { enabled: true, x: 0, y: 0, mirrorOf: "none" };
            ov[extMon.name] = { enabled: true, x: 0, y: 0, mirrorOf: intMon.name };
            _applyEntries(_entriesFromMonitors(ov), intMon.name);
        } else { // "extend"
            const dir = Config.options.displays.direction ?? "left";
            const align = Config.options.displays.alignment ?? "start";
            const rel = _computeRelativeXY(intMon, extMon, dir, align);
            const ov = {};
            ov[intMon.name] = { enabled: true, x: 0, y: 0, mirrorOf: "none" };
            ov[extMon.name] = { enabled: true, x: rel.x, y: rel.y, mirrorOf: "none" };
            _applyEntries(_entriesFromMonitors(ov), extMon.name);
        }
    }

    function cycleProjection() {
        const order = ["extend", "mirror", "external", "internal"];
        const idx = order.indexOf(projectionMode);
        setProjection(order[(idx + 1) % order.length]);
    }

    function setDirection(direction, alignment) {
        const align = alignment ?? (Config.options.displays.alignment ?? "start");
        Config.options.displays.direction = direction;
        Config.options.displays.alignment = align;
        setProjection("extend");
    }

    function swapArrangement() {
        const cur = Config.options.displays.direction ?? "left";
        const flip = cur === "left" ? "right" : (cur === "right" ? "left" : (cur === "above" ? "below" : "above"));
        setDirection(flip, Config.options.displays.alignment ?? "start");
    }

    function setMonitorXY(name, newX, newY) {
        const ov = {};
        for (let i = 0; i < allMonitors.length; i++) {
            const m = allMonitors[i];
            if (m.name === name) {
                ov[m.name] = { enabled: true, x: Math.round(newX), y: Math.round(newY), mirrorOf: "none" };
            } else {
                ov[m.name] = { enabled: !m.disabled, mirrorOf: "none" };
            }
        }
        _applyEntries(_entriesFromMonitors(ov), name);
    }

    function applyMonitorProps(name, props) {
        const ov = {};
        ov[name] = props;
        const entries = _entriesFromMonitors(ov);
        // Ensure we never leave zero active monitors
        if (!entries.some(e => e.enabled)) {
            return;
        }
        _applyEntries(entries, props.enabled === false ? null : name);
    }

    function setPrimary(name) {
        Config.options.displays.primary = name;
        const target = allMonitors.find(m => m.name === name);
        if (!target) return;
        const dx = -(target.x ?? 0);
        const dy = -(target.y ?? 0);
        const ov = {};
        for (let i = 0; i < allMonitors.length; i++) {
            const m = allMonitors[i];
            ov[m.name] = {
                enabled: true,
                x: (m.x ?? 0) + dx,
                y: (m.y ?? 0) + dy,
                mirrorOf: "none"
            };
        }
        _applyEntries(_entriesFromMonitors(ov), name);
    }

    // Window & Workspace Routing
    function targetWorkspaceFor(monitorName) {
        const m = allMonitors.find(x => x.name === monitorName);
        if (m?.activeWorkspace?.id > 0) return m.activeWorkspace.id;
        return monitorName.startsWith("eDP-") ? 1 : 2;
    }

    function moveWindowToMonitor(address, targetMonitorName, followFocus) {
        const wsId = targetWorkspaceFor(targetMonitorName);
        const disp = followFocus ? "movetoworkspace" : "movetoworkspacesilent";
        _runBatch([`dispatch ${disp} ${wsId},address:${address}`]);
    }

    function closeWindow(address) {
        _runBatch([`dispatch closewindow address:${address}`]);
    }

    function moveWindowsToMonitor(addresses, targetMonitorName) {
        if (!addresses || addresses.length === 0) return;
        const wsId = targetWorkspaceFor(targetMonitorName);
        const batch = addresses.map(addr => `dispatch movetoworkspacesilent ${wsId},address:${addr}`);
        _runBatch(batch);
    }

    function closeWindows(addresses) {
        if (!addresses || addresses.length === 0) return;
        const batch = addresses.map(addr => `dispatch closewindow address:${addr}`);
        _runBatch(batch);
    }

    function moveAllWindowsBetween(srcMonitorName, dstMonitorName) {
        const src = allMonitors.find(m => m.name === srcMonitorName);
        if (!src) return;
        const wins = HyprlandData.windowList.filter(w => w.monitor === src.id || w.workspace?.id === src.activeWorkspace?.id);
        moveWindowsToMonitor(wins.map(w => w.address), dstMonitorName);
    }

    function swapActiveWorkspaces() {
        const active = activeMonitors;
        if (active.length < 2) return;
        _runBatch([`dispatch swapactiveworkspaces ${active[0].name} ${active[1].name}`]);
    }
}
