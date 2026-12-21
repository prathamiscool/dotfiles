import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions as CF

Item {
    id: root

    required property Item pager
    property int staggerMs: 45

    property string selectedMonName: Displays.primaryExternal?.name ?? Displays.internalMonitor?.name ?? "eDP-1"
    property var checkedWindows: ({})

    readonly property var selectedMon: {
        const list = Displays.allMonitors;
        for (let i = 0; i < list.length; i++) {
            if (list[i].name === selectedMonName) return list[i];
        }
        return list.length > 0 ? list[0] : null;
    }

    readonly property var uniqueModes: {
        const m = selectedMon;
        if (!m || !m.availableModes) return [];
        const seen = {};
        const out = [];
        for (let i = 0; i < m.availableModes.length; i++) {
            const raw = String(m.availableModes[i]);
            const clean = raw.replace(/Hz$/i, "");
            if (!seen[clean]) {
                seen[clean] = true;
                out.push({ label: raw.replace(/\.00Hz$/i, "Hz"), spec: clean });
            }
        }
        return out.slice(0, 12);
    }

    function shortMonitorName(monId, wsId) {
        const mon = Displays.allMonitors.find(m => m.id === monId)
            ?? Displays.allMonitors.find(m => m.activeWorkspace?.id === wsId)
            ?? null;
        if (!mon) return `M${monId}`;
        return (mon.name ?? "").startsWith("eDP-") ? Translation.tr("Laptop") : (mon.model ? Translation.tr("TV") : mon.name);
    }

    function monitorForWindow(win) {
        return Displays.allMonitors.find(m => m.id === win.monitor)
            ?? Displays.allMonitors.find(m => m.activeWorkspace?.id === win.workspace?.id)
            ?? null;
    }

    function otherMonitorNameForWindow(win) {
        const cur = monitorForWindow(win);
        const list = Displays.allMonitors;
        for (let i = 0; i < list.length; i++) {
            if (!cur || list[i].name !== cur.name) return list[i].name;
        }
        return Displays.primaryExternal?.name ?? Displays.internalMonitor?.name ?? "";
    }

    function isWindowChecked(addr) {
        return checkedWindows[addr] === true;
    }

    function toggleWindowCheck(addr) {
        const copy = Object.assign({}, checkedWindows);
        copy[addr] = !copy[addr];
        checkedWindows = copy;
    }

    function checkedAddressList() {
        const out = [];
        const wins = HyprlandData.windowList;
        for (let i = 0; i < wins.length; i++) {
            if (checkedWindows[wins[i].address]) out.push(wins[i].address);
        }
        return out;
    }

    function uncheckedAddressList() {
        const out = [];
        const wins = HyprlandData.windowList;
        for (let i = 0; i < wins.length; i++) {
            if (!checkedWindows[wins[i].address]) out.push(wins[i].address);
        }
        return out;
    }

    function selectAllWindows(state) {
        const copy = {};
        if (state) {
            const wins = HyprlandData.windowList;
            for (let i = 0; i < wins.length; i++) copy[wins[i].address] = true;
        }
        checkedWindows = copy;
    }

    Component.onCompleted: {
        Displays.refresh();
        HyprlandData.updateAll();
    }

    Flickable {
        id: pageFlick
        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: pageCol.implicitHeight
        boundsBehavior: Flickable.StopAtBounds

        ScrollBar.vertical: ScrollBar {
            policy: pageFlick.contentHeight > pageFlick.height + 2 ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
        }

        ColumnLayout {
            id: pageCol
            width: pageFlick.width
            spacing: 10

            // TOP ROW: Arrangement Canvas + Projection / Clamshell Controls
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 244
                Layout.minimumHeight: 244
                Layout.maximumHeight: 244
                spacing: 10

                // Top Left: Visual Arrangement Canvas + Directions + Identify
                DashboardCard {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 620
                    Layout.fillHeight: true
                    tint: Appearance.colors.colLayer1
                    pager: root.pager
                    staggerMs: root.staggerMs
                    animIndex: 0
                    travelX: -120
                    travelY: -60

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 5

                            MaterialSymbol {
                                text: "monitor"
                                iconSize: 18
                                color: Appearance.colors.colPrimary
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: Translation.tr("Arrangement")
                                font.pixelSize: Appearance.font.pixelSize.normal
                                font.weight: Font.Bold
                                color: Appearance.colors.colOnLayer1
                                elide: Text.ElideRight
                            }

                            Repeater {
                                model: [
                                    { dir: "left",  icon: "west",  tip: Translation.tr("Left") },
                                    { dir: "right", icon: "east",  tip: Translation.tr("Right") },
                                    { dir: "above", icon: "north", tip: Translation.tr("Top") },
                                    { dir: "below", icon: "south", tip: Translation.tr("Down") }
                                ]

                                delegate: RippleButton {
                                    required property var modelData
                                    readonly property bool activeDir: Displays.projectionMode === "extend" && (Config.options.displays.direction ?? "left") === modelData.dir
                                    implicitHeight: 26
                                    implicitWidth: dirBtnRow.implicitWidth + 12
                                    buttonRadius: 13
                                    toggled: activeDir
                                    colBackground: CF.ColorUtils.transparentize(Appearance.colors.colLayer2, 0.35)
                                    colBackgroundHover: Appearance.colors.colLayer2Hover
                                    colBackgroundToggled: Appearance.colors.colPrimary
                                    onClicked: Displays.setDirection(modelData.dir)

                                    contentItem: RowLayout {
                                        id: dirBtnRow
                                        anchors.centerIn: parent
                                        spacing: 3
                                        MaterialSymbol {
                                            text: modelData.icon
                                            iconSize: 13
                                            color: activeDir ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer1
                                        }
                                        StyledText {
                                            text: modelData.tip
                                            font.pixelSize: Appearance.font.pixelSize.smaller - 1
                                            font.weight: activeDir ? Font.Bold : Font.Medium
                                            color: activeDir ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer1
                                        }
                                    }
                                }
                            }

                            RippleButton {
                                implicitHeight: 26
                                implicitWidth: 28
                                buttonRadius: 13
                                colBackground: CF.ColorUtils.transparentize(Appearance.colors.colLayer2, 0.35)
                                colBackgroundHover: Appearance.colors.colLayer2Hover
                                onClicked: Displays.swapArrangement()
                                contentItem: Item {
                                    MaterialSymbol { anchors.centerIn: parent; text: "swap_horiz"; iconSize: 15; color: Appearance.colors.colOnLayer1 }
                                }
                            }

                            RippleButton {
                                implicitHeight: 26
                                implicitWidth: idBtnRow.implicitWidth + 12
                                buttonRadius: 13
                                colBackground: Appearance.colors.colSecondaryContainer
                                colBackgroundHover: Appearance.colors.colSecondaryContainerHover
                                onClicked: Displays.identify()
                                contentItem: RowLayout {
                                    id: idBtnRow
                                    anchors.centerIn: parent
                                    spacing: 4
                                    MaterialSymbol { text: "pin"; iconSize: 14; color: Appearance.colors.colOnSecondaryContainer }
                                    StyledText {
                                        text: Translation.tr("Identify")
                                        font.pixelSize: Appearance.font.pixelSize.smaller - 1
                                        font.weight: Font.DemiBold
                                        color: Appearance.colors.colOnSecondaryContainer
                                    }
                                }
                            }
                        }

                        // Interactive Scaled Canvas
                        Rectangle {
                            id: arrangementCanvas
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 14
                            color: Qt.rgba(0, 0, 0, 0.24)
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.08)
                            clip: true

                            readonly property var bounds: {
                                const mons = Displays.allMonitors;
                                if (!mons || mons.length === 0) return { minX: 0, minY: 0, w: 1920, h: 1080 };
                                let minX = Infinity, minY = Infinity, maxX = -Infinity, maxY = -Infinity;
                                let nextFallbackX = 0;
                                for (let i = 0; i < mons.length; i++) {
                                    const m = mons[i];
                                    const lw = Displays.logicalWidth(m);
                                    const lh = Displays.logicalHeight(m);
                                    const mx = m.disabled ? nextFallbackX : (m.x ?? 0);
                                    const my = m.disabled ? 0 : (m.y ?? 0);
                                    if (!m.disabled) nextFallbackX = Math.max(nextFallbackX, mx + lw + 60);
                                    else nextFallbackX += lw + 60;
                                    minX = Math.min(minX, mx);
                                    minY = Math.min(minY, my);
                                    maxX = Math.max(maxX, mx + lw);
                                    maxY = Math.max(maxY, my + lh);
                                }
                                return { minX: minX, minY: minY, w: Math.max(640, maxX - minX), h: Math.max(480, maxY - minY) };
                            }

                            readonly property real pxScale: {
                                const padW = Math.max(120, width - 48);
                                const padH = Math.max(70, height - 30);
                                return Math.min(padW / bounds.w, padH / bounds.h, 0.14);
                            }

                            readonly property real originX: (width - bounds.w * pxScale) / 2 - bounds.minX * pxScale
                            readonly property real originY: (height - bounds.h * pxScale) / 2 - bounds.minY * pxScale

                            Repeater {
                                model: Displays.allMonitors

                                delegate: Item {
                                    id: monBoxWrap
                                    required property int index
                                    required property var modelData

                                    readonly property int lw: Displays.logicalWidth(modelData)
                                    readonly property int lh: Displays.logicalHeight(modelData)
                                    readonly property bool selected: root.selectedMonName === modelData.name
                                    readonly property bool disabledMon: !!modelData.disabled
                                    readonly property bool mirroredMon: (modelData.mirrorOf ?? "none") !== "none"
                                    readonly property real baseX: disabledMon
                                        ? (index === 0 ? 0 : (arrangementCanvas.bounds.minX + arrangementCanvas.bounds.w - lw))
                                        : (modelData.x ?? 0)
                                    readonly property real baseY: disabledMon ? 0 : (modelData.y ?? 0)

                                    x: arrangementCanvas.originX + baseX * arrangementCanvas.pxScale
                                    y: arrangementCanvas.originY + baseY * arrangementCanvas.pxScale
                                    width: Math.max(54, lw * arrangementCanvas.pxScale)
                                    height: Math.max(38, lh * arrangementCanvas.pxScale)
                                    opacity: disabledMon ? 0.45 : 1.0

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 10
                                        color: selected
                                            ? Appearance.colors.colPrimaryContainer
                                            : CF.ColorUtils.transparentize(Appearance.colors.colSecondaryContainer, 0.25)
                                        border.width: selected ? 2.5 : 1.5
                                        border.color: selected ? Appearance.colors.colPrimary : Qt.rgba(1, 1, 1, 0.28)

                                        ColumnLayout {
                                            anchors.centerIn: parent
                                            width: parent.width - 10
                                            spacing: 1

                                            RowLayout {
                                                Layout.alignment: Qt.AlignHCenter
                                                spacing: 4
                                                Rectangle {
                                                    width: 18; height: 18; radius: 9
                                                    color: selected ? Appearance.colors.colPrimary : Appearance.colors.colSurfaceContainerHigh
                                                    StyledText {
                                                        anchors.centerIn: parent
                                                        text: String(monBoxWrap.index + 1)
                                                        font.pixelSize: 10
                                                        font.weight: Font.Bold
                                                        color: selected ? Appearance.colors.colOnPrimary : Appearance.colors.colOnSurface
                                                    }
                                                }
                                                StyledText {
                                                    text: (modelData.name ?? "").startsWith("eDP-") ? Translation.tr("Laptop") : (modelData.model ?? modelData.name)
                                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                                    font.weight: Font.Bold
                                                    color: Appearance.colors.colOnPrimaryContainer
                                                    elide: Text.ElideRight
                                                }
                                            }

                                            StyledText {
                                                Layout.alignment: Qt.AlignHCenter
                                                text: disabledMon
                                                    ? Translation.tr("Off")
                                                    : (mirroredMon
                                                        ? Translation.tr("Mirrored")
                                                        : `${modelData.width}×${modelData.height} @ ${Math.round(modelData.refreshRate ?? 60)}Hz`)
                                                font.pixelSize: Math.max(9, Appearance.font.pixelSize.smaller - 2)
                                                color: Appearance.colors.colSubtext
                                            }
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: monBoxWrap.disabledMon ? Qt.PointingHandCursor : Qt.OpenHandCursor
                                        drag.target: monBoxWrap.disabledMon ? undefined : monBoxWrap
                                        drag.axis: Drag.XAndYAxis
                                        onPressed: root.selectedMonName = modelData.name
                                        onReleased: {
                                            if (monBoxWrap.disabledMon) return;
                                            const newLogX = (monBoxWrap.x - arrangementCanvas.originX) / arrangementCanvas.pxScale;
                                            const newLogY = (monBoxWrap.y - arrangementCanvas.originY) / arrangementCanvas.pxScale;
                                            if (Math.abs(newLogX - (modelData.x ?? 0)) > 20 || Math.abs(newLogY - (modelData.y ?? 0)) > 20) {
                                                Displays.setMonitorXY(modelData.name, newLogX, newLogY);
                                            } else {
                                                monBoxWrap.x = Qt.binding(() => arrangementCanvas.originX + monBoxWrap.baseX * arrangementCanvas.pxScale);
                                                monBoxWrap.y = Qt.binding(() => arrangementCanvas.originY + monBoxWrap.baseY * arrangementCanvas.pxScale);
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            StyledText {
                                text: Translation.tr("Align:")
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                color: Appearance.colors.colSubtext
                            }

                            Repeater {
                                model: [
                                    { id: "start",  label: Translation.tr("Top / Left") },
                                    { id: "center", label: Translation.tr("Center") },
                                    { id: "end",    label: Translation.tr("Bottom / Right") }
                                ]

                                delegate: RippleButton {
                                    required property var modelData
                                    readonly property bool actAlign: (Config.options.displays.alignment ?? "start") === modelData.id
                                    implicitHeight: 24
                                    implicitWidth: alTxt.implicitWidth + 16
                                    buttonRadius: 12
                                    toggled: actAlign
                                    colBackground: CF.ColorUtils.transparentize(Appearance.colors.colLayer2, 0.4)
                                    colBackgroundToggled: Appearance.colors.colSecondaryContainer
                                    onClicked: Displays.setDirection(Config.options.displays.direction ?? "left", modelData.id)

                                    contentItem: StyledText {
                                        id: alTxt
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        font.pixelSize: Appearance.font.pixelSize.smaller - 1
                                        font.weight: actAlign ? Font.Bold : Font.Normal
                                        color: actAlign ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnLayer1
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            StyledText {
                                text: Translation.tr("Drag screens or pick direction")
                                font.pixelSize: Appearance.font.pixelSize.smaller - 1
                                color: Appearance.colors.colSubtext
                            }
                        }
                    }
                }

                // Top Right: Projection (Win+P) + Clamshell
                DashboardCard {
                    Layout.fillWidth: false
                    Layout.minimumWidth: 390
                    Layout.preferredWidth: 416
                    Layout.maximumWidth: 425
                    Layout.fillHeight: true
                    tint: Appearance.colors.colPrimaryContainer
                    pager: root.pager
                    staggerMs: root.staggerMs
                    animIndex: 1
                    travelX: 120
                    travelY: -60

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            MaterialSymbol {
                                text: "connected_tv"
                                iconSize: 20
                                color: Appearance.colors.colPrimary
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: Translation.tr("Projection (Win+P)")
                                font.pixelSize: Appearance.font.pixelSize.normal
                                font.weight: Font.Bold
                                color: Appearance.colors.colOnPrimaryContainer
                            }

                            Rectangle {
                                implicitHeight: 22
                                implicitWidth: scTxt.implicitWidth + 14
                                radius: 11
                                color: Qt.rgba(1, 1, 1, 0.14)
                                StyledText {
                                    id: scTxt
                                    anchors.centerIn: parent
                                    text: "Super+Alt+D"
                                    font.pixelSize: Appearance.font.pixelSize.smaller - 1
                                    font.weight: Font.DemiBold
                                    color: Appearance.colors.colOnPrimaryContainer
                                }
                            }
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            columns: 2
                            rowSpacing: 6
                            columnSpacing: 6

                            Repeater {
                                model: [
                                    { id: "extend",   title: Translation.tr("Extend"),      icon: "desktop_windows" },
                                    { id: "mirror",   title: Translation.tr("Duplicate"),   icon: "content_copy" },
                                    { id: "external", title: Translation.tr("TV Only"),     icon: "tv" },
                                    { id: "internal", title: Translation.tr("Laptop Only"), icon: "laptop_chromebook" }
                                ]

                                delegate: RippleButton {
                                    required property var modelData
                                    readonly property bool activeProj: Displays.projectionMode === modelData.id
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    buttonRadius: 14
                                    toggled: activeProj
                                    colBackground: Qt.rgba(1, 1, 1, 0.10)
                                    colBackgroundHover: Qt.rgba(1, 1, 1, 0.20)
                                    colBackgroundToggled: Appearance.colors.colPrimary
                                    colBackgroundToggledHover: Appearance.colors.colPrimaryHover
                                    onClicked: Displays.setProjection(modelData.id)

                                    contentItem: RowLayout {
                                        anchors.centerIn: parent
                                        spacing: 8
                                        MaterialSymbol {
                                            text: modelData.icon
                                            iconSize: 20
                                            fill: activeProj ? 1 : 0
                                            color: activeProj ? Appearance.colors.colOnPrimary : Appearance.colors.colOnPrimaryContainer
                                        }
                                        StyledText {
                                            text: modelData.title
                                            font.pixelSize: Appearance.font.pixelSize.small
                                            font.weight: activeProj ? Font.Bold : Font.DemiBold
                                            color: activeProj ? Appearance.colors.colOnPrimary : Appearance.colors.colOnPrimaryContainer
                                        }
                                    }
                                }
                            }
                        }

                        RippleButton {
                            Layout.fillWidth: true
                            implicitHeight: 38
                            buttonRadius: 14
                            toggled: Config.options.displays.clamshell
                            colBackground: Qt.rgba(1, 1, 1, 0.08)
                            colBackgroundHover: Qt.rgba(1, 1, 1, 0.16)
                            colBackgroundToggled: Qt.rgba(0, 0, 0, 0.24)
                            onClicked: Config.options.displays.clamshell = !Config.options.displays.clamshell

                            contentItem: RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 8

                                MaterialSymbol {
                                    text: Config.options.displays.clamshell ? "laptop_mac" : "laptop_windows"
                                    iconSize: 18
                                    color: Config.options.displays.clamshell ? Appearance.colors.colPrimary : Appearance.colors.colSubtext
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    text: Translation.tr("Clamshell: Lid down uses external only")
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    font.weight: Font.Medium
                                    color: Appearance.colors.colOnPrimaryContainer
                                    elide: Text.ElideRight
                                }

                                Rectangle {
                                    implicitWidth: 38
                                    implicitHeight: 22
                                    radius: 11
                                    color: Config.options.displays.clamshell ? Appearance.colors.colPrimary : Qt.rgba(1, 1, 1, 0.22)
                                    Rectangle {
                                        width: 16; height: 16; radius: 8
                                        anchors.verticalCenter: parent.verticalCenter
                                        x: Config.options.displays.clamshell ? parent.width - width - 3 : 3
                                        color: Config.options.displays.clamshell ? Appearance.colors.colOnPrimary : "white"
                                        Behavior on x { NumberAnimation { duration: 150 } }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // BOTTOM ROW: Per-Display Properties + Window & Workspace Manager
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 310
                Layout.minimumHeight: 310
                Layout.maximumHeight: 310
                spacing: 10

                // Bottom Left: Selected Monitor Resolution, Hz, Scale, Orientation, Primary
                DashboardCard {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 530
                    Layout.fillHeight: true
                    tint: Appearance.colors.colLayer1
                    pager: root.pager
                    staggerMs: root.staggerMs
                    animIndex: 2
                    travelX: -120
                    travelY: 80

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 9

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Repeater {
                                model: Displays.allMonitors

                                delegate: RippleButton {
                                    required property int index
                                    required property var modelData
                                    readonly property bool isSel: root.selectedMonName === modelData.name
                                    implicitHeight: 30
                                    implicitWidth: monTabRow.implicitWidth + 18
                                    buttonRadius: 15
                                    toggled: isSel
                                    colBackground: CF.ColorUtils.transparentize(Appearance.colors.colLayer2, 0.35)
                                    colBackgroundToggled: Appearance.colors.colPrimary
                                    onClicked: root.selectedMonName = modelData.name

                                    contentItem: RowLayout {
                                        id: monTabRow
                                        anchors.centerIn: parent
                                        spacing: 5
                                        StyledText {
                                            text: `${index + 1}: ` + ((modelData.name ?? "").startsWith("eDP-") ? Translation.tr("Laptop") : (modelData.model ?? modelData.name))
                                            font.pixelSize: Appearance.font.pixelSize.smaller
                                            font.weight: isSel ? Font.Bold : Font.Medium
                                            color: isSel ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer1
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            RippleButton {
                                visible: root.selectedMon && !root.selectedMon.disabled
                                implicitHeight: 28
                                implicitWidth: primTxt.implicitWidth + 14
                                buttonRadius: 14
                                toggled: root.selectedMon && (root.selectedMon.x === 0 && root.selectedMon.y === 0)
                                colBackground: CF.ColorUtils.transparentize(Appearance.colors.colLayer2, 0.35)
                                colBackgroundToggled: Appearance.colors.colSecondaryContainer
                                onClicked: if (root.selectedMon) Displays.setPrimary(root.selectedMon.name)

                                contentItem: StyledText {
                                    id: primTxt
                                    anchors.centerIn: parent
                                    text: (root.selectedMon && root.selectedMon.x === 0 && root.selectedMon.y === 0)
                                        ? Translation.tr("Main (0,0)") : Translation.tr("Set Main")
                                    font.pixelSize: Appearance.font.pixelSize.smaller - 1
                                    font.weight: Font.DemiBold
                                    color: Appearance.colors.colOnLayer1
                                }
                            }

                            RippleButton {
                                visible: root.selectedMon !== null && (Displays.activeMonitors.length > 1 || !!root.selectedMon?.disabled)
                                implicitHeight: 28
                                implicitWidth: enTxt.implicitWidth + 14
                                buttonRadius: 14
                                toggled: root.selectedMon ? !root.selectedMon.disabled : false
                                colBackground: CF.ColorUtils.transparentize(Appearance.colors.colErrorContainer, 0.5)
                                colBackgroundToggled: Appearance.colors.colPrimaryContainer
                                onClicked: {
                                    if (!root.selectedMon) return;
                                    Displays.applyMonitorProps(root.selectedMon.name, { enabled: !!root.selectedMon.disabled });
                                }

                                contentItem: StyledText {
                                    id: enTxt
                                    anchors.centerIn: parent
                                    text: (root.selectedMon && !root.selectedMon.disabled) ? Translation.tr("Enabled") : Translation.tr("Disabled")
                                    font.pixelSize: Appearance.font.pixelSize.smaller - 1
                                    font.weight: Font.Bold
                                    color: Appearance.colors.colOnLayer1
                                }
                            }
                        }

                        StyledText {
                            text: Translation.tr("Resolution & Refresh Rate")
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            font.weight: Font.DemiBold
                            color: Appearance.colors.colSubtext
                        }

                        Flickable {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 36
                            contentWidth: modesRow.implicitWidth
                            clip: true

                            RowLayout {
                                id: modesRow
                                height: parent.height
                                spacing: 6

                                Repeater {
                                    model: root.uniqueModes

                                    delegate: RippleButton {
                                        required property var modelData
                                        readonly property bool activeMode: root.selectedMon && Displays.modeStringFor(root.selectedMon) === modelData.spec
                                        implicitHeight: 30
                                        implicitWidth: modeTxt.implicitWidth + 18
                                        buttonRadius: 15
                                        toggled: activeMode
                                        colBackground: CF.ColorUtils.transparentize(Appearance.colors.colLayer2, 0.35)
                                        colBackgroundToggled: Appearance.colors.colPrimary
                                        onClicked: {
                                            if (!root.selectedMon) return;
                                            Displays.applyMonitorProps(root.selectedMon.name, { enabled: true, mode: modelData.spec });
                                        }

                                        contentItem: StyledText {
                                            id: modeTxt
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            font.pixelSize: Appearance.font.pixelSize.smaller - 1
                                            font.weight: activeMode ? Font.Bold : Font.Medium
                                            color: activeMode ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer1
                                        }
                                    }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            StyledText {
                                Layout.preferredWidth: 74
                                text: Translation.tr("Scale")
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                font.weight: Font.DemiBold
                                color: Appearance.colors.colSubtext
                            }

                            Repeater {
                                model: [0.75, 1.0, 1.25, 1.5, 1.75, 2.0]

                                delegate: RippleButton {
                                    required property real modelData
                                    readonly property bool activeScale: root.selectedMon && Math.abs((root.selectedMon.scale ?? 1.0) - modelData) < 0.04
                                    Layout.fillWidth: true
                                    implicitHeight: 30
                                    buttonRadius: 15
                                    toggled: activeScale
                                    colBackground: CF.ColorUtils.transparentize(Appearance.colors.colLayer2, 0.35)
                                    colBackgroundToggled: Appearance.colors.colSecondaryContainer
                                    onClicked: {
                                        if (!root.selectedMon) return;
                                        Displays.applyMonitorProps(root.selectedMon.name, { scale: modelData });
                                    }

                                    contentItem: StyledText {
                                        anchors.centerIn: parent
                                        text: `${modelData}×`
                                        font.pixelSize: Appearance.font.pixelSize.smaller - 1
                                        font.weight: activeScale ? Font.Bold : Font.Medium
                                        color: activeScale ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnLayer1
                                    }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            StyledText {
                                Layout.preferredWidth: 74
                                text: Translation.tr("Rotation")
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                font.weight: Font.DemiBold
                                color: Appearance.colors.colSubtext
                            }

                            Repeater {
                                model: [
                                    { t: 0, label: "0°" },
                                    { t: 1, label: "90°" },
                                    { t: 2, label: "180°" },
                                    { t: 3, label: "270°" }
                                ]

                                delegate: RippleButton {
                                    required property var modelData
                                    readonly property bool activeTr: root.selectedMon && (root.selectedMon.transform ?? 0) === modelData.t
                                    Layout.fillWidth: true
                                    implicitHeight: 30
                                    buttonRadius: 15
                                    toggled: activeTr
                                    colBackground: CF.ColorUtils.transparentize(Appearance.colors.colLayer2, 0.35)
                                    colBackgroundToggled: Appearance.colors.colSecondaryContainer
                                    onClicked: {
                                        if (!root.selectedMon) return;
                                        Displays.applyMonitorProps(root.selectedMon.name, { transform: modelData.t });
                                    }

                                    contentItem: StyledText {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        font.pixelSize: Appearance.font.pixelSize.smaller - 1
                                        font.weight: activeTr ? Font.Bold : Font.Medium
                                        color: activeTr ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnLayer1
                                    }
                                }
                            }

                            RippleButton {
                                implicitHeight: 30
                                implicitWidth: vrrTxt.implicitWidth + 16
                                buttonRadius: 15
                                toggled: !!root.selectedMon?.vrr
                                colBackground: CF.ColorUtils.transparentize(Appearance.colors.colLayer2, 0.35)
                                colBackgroundToggled: Appearance.colors.colPrimary
                                onClicked: {
                                    if (!root.selectedMon) return;
                                    Displays.applyMonitorProps(root.selectedMon.name, { vrr: !root.selectedMon.vrr });
                                }
                                contentItem: StyledText {
                                    id: vrrTxt
                                    anchors.centerIn: parent
                                    text: "VRR"
                                    font.pixelSize: Appearance.font.pixelSize.smaller - 1
                                    font.weight: Font.Bold
                                    color: root.selectedMon?.vrr ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer1
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }
                    }
                }

                // Bottom Right: Window Keep / Close / Move Manager
                DashboardCard {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 510
                    Layout.fillHeight: true
                    tint: Appearance.colors.colLayer1
                    pager: root.pager
                    staggerMs: root.staggerMs
                    animIndex: 3
                    travelX: 120
                    travelY: 80

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            MaterialSymbol {
                                text: "view_quilt"
                                iconSize: 18
                                color: Appearance.colors.colPrimary
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: Translation.tr("Windows")
                                font.pixelSize: Appearance.font.pixelSize.normal
                                font.weight: Font.Bold
                                color: Appearance.colors.colOnLayer1
                                elide: Text.ElideRight
                            }

                            RippleButton {
                                visible: Displays.activeMonitors.length >= 2
                                implicitHeight: 26
                                implicitWidth: swapWsRow.implicitWidth + 12
                                buttonRadius: 13
                                colBackground: CF.ColorUtils.transparentize(Appearance.colors.colLayer2, 0.35)
                                onClicked: Displays.swapActiveWorkspaces()
                                contentItem: RowLayout {
                                    id: swapWsRow
                                    anchors.centerIn: parent
                                    spacing: 4
                                    MaterialSymbol { text: "sync_alt"; iconSize: 14; color: Appearance.colors.colPrimary }
                                    StyledText {
                                        text: Translation.tr("Swap Screens")
                                        font.pixelSize: Appearance.font.pixelSize.smaller - 1
                                        color: Appearance.colors.colOnLayer1
                                    }
                                }
                            }

                            RippleButton {
                                visible: Displays.primaryExternal !== null
                                implicitHeight: 26
                                implicitWidth: allTvTxt.implicitWidth + 12
                                buttonRadius: 13
                                colBackground: CF.ColorUtils.transparentize(Appearance.colors.colLayer2, 0.35)
                                onClicked: {
                                    if (Displays.internalMonitor && Displays.primaryExternal)
                                        Displays.moveAllWindowsBetween(Displays.internalMonitor.name, Displays.primaryExternal.name);
                                }
                                contentItem: StyledText {
                                    id: allTvTxt
                                    anchors.centerIn: parent
                                    text: Translation.tr("All → TV")
                                    font.pixelSize: Appearance.font.pixelSize.smaller - 1
                                    color: Appearance.colors.colOnLayer1
                                }
                            }

                            RippleButton {
                                visible: Displays.internalMonitor !== null && Displays.primaryExternal !== null
                                implicitHeight: 26
                                implicitWidth: allLapTxt.implicitWidth + 12
                                buttonRadius: 13
                                colBackground: CF.ColorUtils.transparentize(Appearance.colors.colLayer2, 0.35)
                                onClicked: {
                                    if (Displays.internalMonitor && Displays.primaryExternal)
                                        Displays.moveAllWindowsBetween(Displays.primaryExternal.name, Displays.internalMonitor.name);
                                }
                                contentItem: StyledText {
                                    id: allLapTxt
                                    anchors.centerIn: parent
                                    text: Translation.tr("All → Laptop")
                                    font.pixelSize: Appearance.font.pixelSize.smaller - 1
                                    color: Appearance.colors.colOnLayer1
                                }
                            }
                        }

                        ListView {
                            id: winListView
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 5
                            model: HyprlandData.windowList

                            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                            delegate: Rectangle {
                                required property var modelData
                                readonly property var curMon: root.monitorForWindow(modelData)
                                readonly property string dstMonName: root.otherMonitorNameForWindow(modelData)
                                readonly property bool checked: root.isWindowChecked(modelData.address)

                                width: winListView.width
                                height: 34
                                radius: 10
                                color: checked
                                    ? CF.ColorUtils.transparentize(Appearance.colors.colPrimaryContainer, 0.45)
                                    : CF.ColorUtils.transparentize(Appearance.colors.colLayer2, 0.48)
                                border.width: checked ? 1 : 0
                                border.color: Appearance.colors.colPrimary

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 8

                                    RippleButton {
                                        implicitWidth: 22
                                        implicitHeight: 22
                                        buttonRadius: 6
                                        toggled: checked
                                        colBackground: Qt.rgba(1, 1, 1, 0.12)
                                        colBackgroundToggled: Appearance.colors.colPrimary
                                        onClicked: root.toggleWindowCheck(modelData.address)
                                        contentItem: Item {
                                            MaterialSymbol {
                                                visible: checked
                                                anchors.centerIn: parent
                                                text: "check"
                                                iconSize: 15
                                                color: Appearance.colors.colOnPrimary
                                            }
                                        }
                                    }

                                    Rectangle {
                                        implicitHeight: 20
                                        implicitWidth: mBadgeTxt.implicitWidth + 10
                                        radius: 10
                                        color: (curMon?.name ?? "").startsWith("eDP-")
                                            ? Appearance.colors.colSecondaryContainer
                                            : Appearance.colors.colPrimaryContainer
                                        StyledText {
                                            id: mBadgeTxt
                                            anchors.centerIn: parent
                                            text: `${root.shortMonitorName(modelData.monitor, modelData.workspace?.id)} · ${modelData.workspace?.id ?? "?"}`
                                            font.pixelSize: 10
                                            font.weight: Font.Bold
                                            color: Appearance.colors.colOnPrimaryContainer
                                        }
                                    }

                                    StyledText {
                                        Layout.fillWidth: true
                                        text: (modelData.title && modelData.title !== "") ? modelData.title : (modelData.class ?? "Window")
                                        font.pixelSize: Appearance.font.pixelSize.smaller
                                        color: Appearance.colors.colOnLayer1
                                        elide: Text.ElideRight
                                    }

                                    RippleButton {
                                        visible: dstMonName !== ""
                                        implicitHeight: 24
                                        implicitWidth: mvTxt.implicitWidth + 12
                                        buttonRadius: 12
                                        colBackground: Qt.rgba(1, 1, 1, 0.12)
                                        colBackgroundHover: Appearance.colors.colPrimaryContainer
                                        onClicked: Displays.moveWindowToMonitor(modelData.address, dstMonName, false)
                                        contentItem: StyledText {
                                            id: mvTxt
                                            anchors.centerIn: parent
                                            text: dstMonName.startsWith("eDP-") ? "→ Laptop" : "→ TV"
                                            font.pixelSize: 10
                                            font.weight: Font.DemiBold
                                            color: Appearance.colors.colOnLayer1
                                        }
                                    }

                                    RippleButton {
                                        implicitWidth: 24
                                        implicitHeight: 24
                                        buttonRadius: 12
                                        colBackground: Qt.rgba(1, 1, 1, 0.08)
                                        colBackgroundHover: Appearance.colors.colErrorContainer
                                        onClicked: Displays.closeWindow(modelData.address)
                                        contentItem: Item {
                                            MaterialSymbol {
                                                anchors.centerIn: parent
                                                text: "close"
                                                iconSize: 14
                                                color: Appearance.colors.colOnLayer1
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            RippleButton {
                                implicitHeight: 28
                                implicitWidth: selAllTxt.implicitWidth + 14
                                buttonRadius: 14
                                colBackground: CF.ColorUtils.transparentize(Appearance.colors.colLayer2, 0.35)
                                onClicked: root.selectAllWindows(root.checkedAddressList().length < HyprlandData.windowList.length)
                                contentItem: StyledText {
                                    id: selAllTxt
                                    anchors.centerIn: parent
                                    text: root.checkedAddressList().length > 0
                                        ? Translation.tr("%1 checked").arg(root.checkedAddressList().length)
                                        : Translation.tr("Select all")
                                    font.pixelSize: Appearance.font.pixelSize.smaller - 1
                                    color: Appearance.colors.colOnLayer1
                                }
                            }

                            RippleButton {
                                enabled: root.checkedAddressList().length > 0 && Displays.primaryExternal !== null
                                opacity: enabled ? 1.0 : 0.42
                                implicitHeight: 28
                                implicitWidth: mvTvTxt.implicitWidth + 14
                                buttonRadius: 14
                                colBackground: Appearance.colors.colPrimaryContainer
                                onClicked: Displays.moveWindowsToMonitor(root.checkedAddressList(), Displays.primaryExternal.name)
                                contentItem: StyledText {
                                    id: mvTvTxt
                                    anchors.centerIn: parent
                                    text: Translation.tr("Checked → TV")
                                    font.pixelSize: Appearance.font.pixelSize.smaller - 1
                                    font.weight: Font.DemiBold
                                    color: Appearance.colors.colOnPrimaryContainer
                                }
                            }

                            RippleButton {
                                enabled: root.checkedAddressList().length > 0 && Displays.internalMonitor !== null
                                opacity: enabled ? 1.0 : 0.42
                                implicitHeight: 28
                                implicitWidth: mvLapTxt.implicitWidth + 14
                                buttonRadius: 14
                                colBackground: Appearance.colors.colSecondaryContainer
                                onClicked: Displays.moveWindowsToMonitor(root.checkedAddressList(), Displays.internalMonitor.name)
                                contentItem: StyledText {
                                    id: mvLapTxt
                                    anchors.centerIn: parent
                                    text: Translation.tr("Checked → Laptop")
                                    font.pixelSize: Appearance.font.pixelSize.smaller - 1
                                    font.weight: Font.DemiBold
                                    color: Appearance.colors.colOnSecondaryContainer
                                }
                            }

                            Item { Layout.fillWidth: true }

                            RippleButton {
                                enabled: root.checkedAddressList().length > 0 && root.uncheckedAddressList().length > 0
                                opacity: enabled ? 1.0 : 0.42
                                implicitHeight: 28
                                implicitWidth: keepTxt.implicitWidth + 14
                                buttonRadius: 14
                                colBackground: Appearance.colors.colErrorContainer
                                onClicked: {
                                    Displays.closeWindows(root.uncheckedAddressList());
                                    root.checkedWindows = ({});
                                }
                                contentItem: StyledText {
                                    id: keepTxt
                                    anchors.centerIn: parent
                                    text: Translation.tr("Keep Only Checked")
                                    font.pixelSize: Appearance.font.pixelSize.smaller - 1
                                    font.weight: Font.Bold
                                    color: Appearance.colors.colOnErrorContainer
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
