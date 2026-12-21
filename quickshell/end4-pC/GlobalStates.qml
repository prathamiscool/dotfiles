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
    property real stripeShaderTime: 0
    property real stripeAudioBass: 0
    property real stripeAudioEnergy: 0
    property real stripeAudioBeat: 0
    property real _stripeBassAvg: 0
    property real stripeShaderFade: (musicPlaying && musicShaderMode === "trippy") ? 1 : 0
    Behavior on stripeShaderFade {
        NumberAnimation { duration: 1100; easing.type: Easing.InOutSine }
    }
    FrameAnimation {
        running: root.stripeShaderFade > 0.002
        onTriggered: {
            const dt = Math.min(frameTime, 0.05);
            const pts = root.visualizerPoints;
            let bassSum = 0;
            let bassCount = 0;
            let energySum = 0;
            let energyCount = 0;
            if (pts && pts.length > 0) {
                const bEnd = Math.min(6, pts.length);
                for (let i = 0; i < bEnd; i++) {
                    bassSum += pts[i];
                    bassCount++;
                }
                const eEnd = Math.min(32, pts.length);
                for (let i = 0; i < eEnd; i++) {
                    energySum += pts[i];
                    energyCount++;
                }
            }
            const bassRaw = bassCount > 0 ? Math.min(1, (bassSum / bassCount) / 620) : 0;
            const energyRaw = energyCount > 0 ? Math.min(1, (energySum / energyCount) / 520) : 0;
            root.stripeAudioBass += (bassRaw - root.stripeAudioBass) * Math.min(1, dt * 10);
            root.stripeAudioEnergy += (energyRaw - root.stripeAudioEnergy) * Math.min(1, dt * 8);
            root._stripeBassAvg += (bassRaw - root._stripeBassAvg) * Math.min(1, dt * 1.8);
            if (bassRaw > root._stripeBassAvg * 1.25 + 0.04 && bassRaw > 0.20) {
                root.stripeAudioBeat = Math.min(1, root.stripeAudioBeat + (bassRaw - root._stripeBassAvg) * 1.8);
            }
            root.stripeAudioBeat *= Math.exp(-dt * 4.5);
            root.stripeShaderTime += dt * (0.09 + 0.42 * root.stripeAudioEnergy + 0.35 * root.stripeAudioBeat);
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