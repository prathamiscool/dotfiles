import qs.modules.common
import qs.services
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
pragma Singleton
pragma ComponentBehavior: Bound

Singleton {
    id: root
    signal requestBluetoothDialog()
    property bool barOpen: true
    property bool barShown: false
    readonly property bool flameHideRequested: barShown || overviewOpen || wallpaperSelectorOpen
    property color flameColorTop: "#e60026"
    property color flameColorBottom: "#e60026"
    Behavior on flameColorTop { ColorAnimation { duration: 450 } }
    Behavior on flameColorBottom { ColorAnimation { duration: 450 } }

    FileView {
        id: flameHideStateFile
        path: Qt.resolvedUrl(`${Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"}/qs-bar-shown`)
        onLoadFailed: setText(root.flameHideRequested ? "1" : "0")
        onLoaded: setText(root.flameHideRequested ? "1" : "0")
    }

    function _applyFlameColors(raw) {
        const s = (raw ?? "").trim();
        if (!s) return;
        try {
            const parsed = JSON.parse(s);
            if (parsed.top) root.flameColorTop = parsed.top;
            if (parsed.bottom) root.flameColorBottom = parsed.bottom;
        } catch (e) {
            if (s.startsWith("#")) {
                root.flameColorTop = s;
                root.flameColorBottom = s;
            }
        }
    }

    FileView {
        id: flameColorStateFile
        path: Qt.resolvedUrl(`${Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"}/qs-flame-color`)
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root._applyFlameColors(text())
        onLoadedChanged: root._applyFlameColors(text())
    }

    onFlameHideRequestedChanged: flameHideStateFile.setText(flameHideRequested ? "1" : "0")

    property bool barStyleEditorOpen: false
    property bool crosshairOpen: false
    property bool equalizerOpen: false
    property bool sidebarLeftOpen: false
    property bool sidebarRightOpen: false
    property bool mediaControlsOpen: false
    property bool osdBrightnessOpen: false
    property bool settingsOpen: false
    property bool displayProjectOpen: false
    property bool osdVolumeOpen: false
    property bool oskOpen: false
    property bool overlayOpen: false
    property bool overviewOpen: false
    property bool regionSelectorOpen: false
    property bool searchOpen: false
    property bool screenLocked: false
    property bool screenLockContainsCharacters: false
    property bool screenUnlockFailed: false
    property bool screenTranslatorOpen: false
    property bool sessionOpen: false
    property bool superDown: false
    property bool superReleaseMightTrigger: true
    property bool wallpaperSelectorOpen: false
    property bool workspaceShowNumbers: false
    property var settingsTarget: null

    function openSettingsAt(pageId, label, section, subsection) {
        root.settingsOpen = true;
        Qt.callLater(() => {
            root.settingsTarget = { page: pageId, label: label ?? "", section: section ?? "", subsection: subsection ?? "" };
        });
    }
    property Item currentPageInstance: null
    property list<real> visualizerPoints: []
    readonly property bool musicPlaying: MprisController.isPlaying
    readonly property string musicShaderMode: Config.options?.appearance?.musicShaderMode ?? "trippy"
    readonly property string shaderWallMode: Config.options?.appearance?.shaderWallpaper?.mode ?? "off"
    readonly property int shaderWallEffect: Config.options?.appearance?.shaderWallpaper?.effect ?? 0
    readonly property string shaderWallPalette: Config.options?.appearance?.shaderWallpaper?.palette ?? "auto"
    readonly property bool shaderWallManualOn: shaderWallMode === "on" || shaderWallMode === "always"
    readonly property bool shaderWallActive: shaderWallManualOn
        || (musicShaderMode === "extraTrippy" && musicPlaying)
    readonly property var _paletteMap: ({
        "cyber":   ["#00f5d4", "#7b2cbf", "#ff006e"],
        "solar":   ["#ff4d00", "#ffb703", "#d90429"],
        "ocean":   ["#00bbf9", "#00f5d4", "#3a0ca3"],
        "vapor":   ["#ff2a85", "#00e5ff", "#8338ec"],
        "emerald": ["#2ec4b6", "#80ed99", "#184e77"],
        "crimson": ["#e63946", "#ffbe0b", "#7209b7"],
        "rose":    ["#ff758f", "#b5179e", "#4361ee"]
    })
    function paletteColor(pal, slot) {
        const entry = _paletteMap[pal];
        if (entry && entry[slot]) return entry[slot];
        if (slot === 0) return Appearance.colors.colCompPrimary;
        if (slot === 1) return Appearance.colors.colCompSecondary;
        return Appearance.colors.colCompTertiary;
    }
    readonly property real shaderWallRainbow: (shaderWallManualOn && shaderWallPalette === "rainbow") ? 1.0 : 0.0
    readonly property color shaderWallColor1: shaderWallManualOn ? paletteColor(shaderWallPalette, 0) : Appearance.colors.colCompPrimary
    readonly property color shaderWallColor2: shaderWallManualOn ? paletteColor(shaderWallPalette, 1) : Appearance.colors.colCompSecondary
    readonly property color shaderWallColor3: shaderWallManualOn ? paletteColor(shaderWallPalette, 2) : Appearance.colors.colCompTertiary
    property real stripeShaderTime: 0
    property real stripeAudioBass: 0
    property real stripeAudioMid: 0
    property real stripeAudioPresence: 0
    property real stripeAudioTreble: 0
    property real stripeAudioCentroid: 0.45
    property vector4d stripeAudioBands: Qt.vector4d(stripeAudioBass, stripeAudioMid, stripeAudioPresence, stripeAudioTreble)
    property real stripeAudioEnergy: 0
    property real stripeAudioBeat: 0
    property real _stripeBassAvg: 0
    property real stripeShaderFade: (musicPlaying && (musicShaderMode === "trippy" || musicShaderMode === "extraTrippy")) ? 1 : 0
    property real extraTrippyWallpaperFade: shaderWallActive ? 1 : 0
    Behavior on stripeShaderFade {
        NumberAnimation { duration: 1100; easing.type: Easing.InOutSine }
    }
    Behavior on extraTrippyWallpaperFade {
        NumberAnimation { duration: 900; easing.type: Easing.InOutSine }
    }
    FrameAnimation {
        running: root.stripeShaderFade > 0.002 || root.extraTrippyWallpaperFade > 0.002
        onTriggered: {
            const dt = Math.min(frameTime, 0.05);
            const pts = root.musicPlaying ? root.visualizerPoints : [];
            let bassSum = 0, bassN = 0;
            let midSum = 0, midN = 0;
            let presSum = 0, presN = 0;
            let trebSum = 0, trebN = 0;
            let weightedFreq = 0, totalSpec = 0;

            if (pts && pts.length > 0) {
                const n = pts.length;
                for (let i = 0; i < n; i++) {
                    const v = Math.max(0, pts[i]);
                    if (i < 6) { bassSum += v; bassN++; }
                    else if (i < 19) { midSum += v; midN++; }
                    else if (i < 34) { presSum += v; presN++; }
                    else { trebSum += v; trebN++; }
                    weightedFreq += v * (i / Math.max(1, n - 1));
                    totalSpec += v;
                }
            }

            const bassRaw = bassN > 0 ? Math.min(1, (bassSum / bassN) / 560) : 0;
            const midRaw = midN > 0 ? Math.min(1, (midSum / midN) / 420) : 0;
            const presRaw = presN > 0 ? Math.min(1, (presSum / presN) / 340) : 0;
            const trebRaw = trebN > 0 ? Math.min(1, (trebSum / trebN) / 260) : 0;
            const centroidRaw = totalSpec > 1e-3 ? Math.min(1, Math.max(0, weightedFreq / totalSpec * 1.45)) : root.stripeAudioCentroid;

            // Smooth dual-envelope tracking: expressive attack, lyrical sustain on vocals/melody
            root.stripeAudioBass += (bassRaw - root.stripeAudioBass) * Math.min(1, dt * (bassRaw > root.stripeAudioBass ? 7.5 : 3.2));
            root.stripeAudioMid += (midRaw - root.stripeAudioMid) * Math.min(1, dt * (midRaw > root.stripeAudioMid ? 11.0 : 4.2));
            root.stripeAudioPresence += (presRaw - root.stripeAudioPresence) * Math.min(1, dt * (presRaw > root.stripeAudioPresence ? 13.0 : 4.8));
            root.stripeAudioTreble += (trebRaw - root.stripeAudioTreble) * Math.min(1, dt * (trebRaw > root.stripeAudioTreble ? 15.0 : 6.0));
            root.stripeAudioCentroid += (centroidRaw - root.stripeAudioCentroid) * Math.min(1, dt * 4.5);

            const musicalEnergy = 0.22 * root.stripeAudioBass + 0.38 * root.stripeAudioMid + 0.26 * root.stripeAudioPresence + 0.14 * root.stripeAudioTreble;
            root.stripeAudioEnergy += (musicalEnergy - root.stripeAudioEnergy) * Math.min(1, dt * 6.5);

            root._stripeBassAvg += (bassRaw - root._stripeBassAvg) * Math.min(1, dt * 1.5);
            if (bassRaw > root._stripeBassAvg * 1.28 + 0.05 && bassRaw > 0.25) {
                root.stripeAudioBeat = Math.min(1, root.stripeAudioBeat + (bassRaw - root._stripeBassAvg) * 0.9);
            }
            root.stripeAudioBeat *= Math.exp(-dt * 3.8);

            // Advance fluid phase steadily with vocals, chords, and melody rather than drum spikes
            root.stripeShaderTime += dt * (0.075 + 0.26 * root.stripeAudioMid + 0.22 * root.stripeAudioPresence + 0.08 * root.stripeAudioTreble + 0.08 * root.stripeAudioBass);
        }
    }
    property bool desktopWidgetKeyboardFocus: false
    property bool desktopMenuOpen: false
    property var desktopMenuScreen: null
    property real desktopMenuX: 0
    property real desktopMenuY: 0
    property string wallpaperSelectorTarget: "wallpaper"
    property bool dropShelfOpen: false
    property real dropShelfX: 0
    property real dropShelfY: 0
    property string osdIndicatorType: "volume"
    property bool barCenterOnly: false
    property int dashboardPage: 0
    property string dashboardGroup: ""
    property var frameHover: ({})
    function setFrameHover(screenName, side, hovered) {
        const key = `${screenName}:${side}`;
        if ((root.frameHover[key] ?? false) === hovered) return;
        const next = Object.assign({}, root.frameHover);
        next[key] = hovered;
        root.frameHover = next;
    }
    function isFrameHovered(screenName, side) {
        return root.frameHover[`${screenName}:${side}`] ?? false;
    }
    property bool diSessionOpen: false
    property bool startupLockPending: true

    Timer {
        interval: 3000
        running: true
        onTriggered: root.startupLockPending = false
    }

    readonly property bool dynamicIslandEnabled: Config.options.bar.layouts.leftLayout.includes("dynamicIsland")
        || Config.options.bar.layouts.middleLayout.includes("dynamicIsland")
        || Config.options.bar.layouts.rightLayout.includes("dynamicIsland")

    signal centeredWallpaperThumpRequested()

    // Shared by desktop (Background) and lock screen (LockSurface) scroll-to-cycle
    readonly property var centeredShapeOptions: [
        "Circle", "Square", "Slanted", "Arch", "Arrow", "SemiCircle", "Oval", "Pill",
        "Triangle", "Diamond", "ClamShell", "Pentagon", "Gem", "Sunny", "VerySunny",
        "Cookie4Sided", "Cookie6Sided", "Cookie7Sided", "Cookie9Sided", "Cookie12Sided",
        "Ghostish", "Clover4Leaf", "Clover8Leaf", "Burst", "SoftBurst", "Flower",
        "Puffy", "PuffyDiamond", "PixelCircle", "Bun", "Heart"
    ]
    function cycleCenteredWallpaperShape(direction) {
        const opts = root.centeredShapeOptions
        const i = opts.indexOf(Config.options.background.centeredWallpaperShape)
        Config.options.background.centeredWallpaperShape = opts[(i + direction + opts.length) % opts.length]
    }

    readonly property var hotCornerOptions: [
        { displayName: Translation.tr("None"),                  value: "none" },
        { displayName: Translation.tr("Left Sidebar"),           value: "sidebarLeftOpen" },
        { displayName: Translation.tr("Right Sidebar"),          value: "sidebarRightOpen" },
        { displayName: Translation.tr("Overview Launcher"),               value: "overviewOpen" },
        { displayName: Translation.tr("Wallpaper Selector"),     value: "wallpaperSelectorOpen" },
        { displayName: Translation.tr("Media Controls"),         value: "mediaControlsOpen" },
        { displayName: Translation.tr("Overlay"),                value: "overlayOpen" },
        { displayName: Translation.tr("ScreenShot Region"),        value: "regionSelectorOpen" },
        { displayName: Translation.tr("Screen Translator"),      value: "screenTranslatorOpen" },
        { displayName: Translation.tr("On-screen Keyboard"),     value: "oskOpen" },
        { displayName: Translation.tr("Session Menu"),           value: "sessionOpen" },
        { displayName: Translation.tr("Equalizer"),           value: "equalizerOpen" }
    ]

    function toggleState(name) {
        if (!name || name === "none") return;
        root[name] = !root[name];
    }
    
    onSidebarRightOpenChanged: {
        if (GlobalStates.sidebarRightOpen) {
            Notifications.timeoutAll();
            Notifications.markAllRead();
        }
    }

    Timer {
        id: barRefreshTimer
        interval: 200
        repeat: false
        onTriggered: {
            root.barOpen = true
        }
    }

    function refreshBar() {
        if (!root.barOpen) return;
        root.barOpen = false
        barRefreshTimer.restart()
    }

    CompositorGlobalShortcut {
        name: "workspaceNumber"
        description: "Hold to show workspace numbers, release to show icons"
        onPressed: { root.superDown = true }
        onReleased: { root.superDown = false }
    }

    IpcHandler {
        target: "background"
        function toggleCenteredWallpaper(): void {
            Config.options.background.centeredWallpaper = !Config.options.background.centeredWallpaper
        }
    }

     CompositorGlobalShortcut {
        name: "centeredWallpaperToggle"
        description: "Toggles centered wallpaper"
        onPressed: {
            Config.options.background.centeredWallpaper = !Config.options.background.centeredWallpaper
        }
    }
}