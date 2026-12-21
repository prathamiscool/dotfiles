import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions as CF

Scope {
    id: root

    IpcHandler {
        target: "displayProject"
        function toggle(): void {
            Displays.refresh();
            GlobalStates.displayProjectOpen = !GlobalStates.displayProjectOpen;
        }
        function open(): void {
            Displays.refresh();
            GlobalStates.displayProjectOpen = true;
        }
        function close(): void {
            GlobalStates.displayProjectOpen = false;
        }
        function cycle(): void {
            Displays.cycleProjection();
        }
    }

    CompositorGlobalShortcut {
        name: "displayProjectToggle"
        description: "Opens Windows-style Win+P Display Project switcher"
        onPressed: {
            Displays.refresh();
            GlobalStates.displayProjectOpen = !GlobalStates.displayProjectOpen;
        }
    }

    PanelWindow {
        id: panelWindow
        visible: GlobalStates.displayProjectOpen
        color: "transparent"
        exclusiveZone: 0
        WlrLayershell.namespace: "quickshell:displayProject"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        property int hoveredIdx: -1

        readonly property var modes: [
            { id: "internal", title: Translation.tr("PC screen only"),    desc: Translation.tr("Keep only laptop display active"),            icon: "laptop_chromebook" },
            { id: "mirror",   title: Translation.tr("Duplicate"),         desc: Translation.tr("Show the same content on both screens"),      icon: "content_copy" },
            { id: "extend",   title: Translation.tr("Extend"),            desc: Translation.tr("Use external TV/monitor as extra desktop"),   icon: "desktop_windows" },
            { id: "external", title: Translation.tr("Second screen only"),desc: Translation.tr("Use only Sony TV / external display"),        icon: "tv" }
        ]

        onVisibleChanged: {
            if (visible) {
                GlobalFocusGrab.addDismissable(panelWindow);
                cardItem.forceActiveFocus();
            } else {
                GlobalFocusGrab.removeDismissable(panelWindow);
            }
        }

        Connections {
            target: GlobalFocusGrab
            function onDismissed() {
                if (panelWindow.visible) GlobalStates.displayProjectOpen = false;
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: GlobalStates.displayProjectOpen = false
        }

        Rectangle {
            id: cardItem
            anchors.right: parent.right
            anchors.rightMargin: 24
            anchors.verticalCenter: parent.verticalCenter
            width: 340
            height: mainCol.implicitHeight + 28
            radius: Appearance.rounding.large
            color: Appearance.colors.colUiBackground
            border.width: 1
            border.color: CF.ColorUtils.transparentize(Appearance.colors.colOutlineVariant, 0.45)

            WindowGlass {
                anchors.fill: parent
                cardRadius: parent.radius
                tint: Appearance.colors.colUiBackground
                tintStrength: 0.85
                musicFlow: true
            }

            MouseArea { anchors.fill: parent } // stop click-through dismiss

            focus: true
            Keys.onEscapePressed: GlobalStates.displayProjectOpen = false
            Keys.onUpPressed: {
                const cur = Math.max(0, panelWindow.modes.findIndex(m => m.id === Displays.projectionMode));
                const next = (cur - 1 + panelWindow.modes.length) % panelWindow.modes.length;
                Displays.setProjection(panelWindow.modes[next].id);
            }
            Keys.onDownPressed: {
                const cur = Math.max(0, panelWindow.modes.findIndex(m => m.id === Displays.projectionMode));
                const next = (cur + 1) % panelWindow.modes.length;
                Displays.setProjection(panelWindow.modes[next].id);
            }
            Keys.onReturnPressed: GlobalStates.displayProjectOpen = false

            ColumnLayout {
                id: mainCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 14
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    MaterialSymbol {
                        text: "connected_tv"
                        iconSize: 22
                        color: Appearance.colors.colPrimary
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: Translation.tr("Project")
                        font.pixelSize: Appearance.font.pixelSize.larger
                        font.weight: Font.Bold
                        color: Appearance.colors.colOnSurface
                    }

                    RippleButton {
                        implicitHeight: 28
                        implicitWidth: idRow.implicitWidth + 16
                        buttonRadius: 14
                        colBackground: CF.ColorUtils.transparentize(Appearance.colors.colLayer2, 0.35)
                        colBackgroundHover: Appearance.colors.colLayer2Hover
                        onClicked: Displays.identify()

                        contentItem: RowLayout {
                            id: idRow
                            anchors.centerIn: parent
                            spacing: 4
                            MaterialSymbol { text: "pin"; iconSize: 15; color: Appearance.colors.colPrimary }
                            StyledText {
                                text: Translation.tr("Identify")
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                color: Appearance.colors.colOnSurface
                            }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: panelWindow.modes

                        delegate: RippleButton {
                            required property var modelData
                            readonly property bool active: Displays.projectionMode === modelData.id
                            readonly property bool disabledBtn: (modelData.id !== "internal") && !Displays.hasExternalMonitor

                            Layout.fillWidth: true
                            implicitHeight: 56
                            buttonRadius: 14
                            enabled: !disabledBtn
                            opacity: disabledBtn ? 0.42 : 1.0
                            toggled: active
                            colBackground: CF.ColorUtils.transparentize(Appearance.colors.colLayer1, 0.35)
                            colBackgroundHover: Appearance.colors.colLayer1Hover
                            colBackgroundToggled: Appearance.colors.colPrimaryContainer
                            colBackgroundToggledHover: Appearance.colors.colPrimaryContainerHover
                            onClicked: {
                                Displays.setProjection(modelData.id);
                            }

                            contentItem: RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 12

                                MaterialSymbol {
                                    text: modelData.icon
                                    iconSize: 22
                                    fill: active ? 1 : 0
                                    color: active ? Appearance.colors.colPrimary : Appearance.colors.colOnSurface
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1
                                    StyledText {
                                        Layout.fillWidth: true
                                        text: modelData.title
                                        font.pixelSize: Appearance.font.pixelSize.normal
                                        font.weight: active ? Font.Bold : Font.DemiBold
                                        color: active ? Appearance.colors.colOnPrimaryContainer : Appearance.colors.colOnSurface
                                    }
                                    StyledText {
                                        Layout.fillWidth: true
                                        text: modelData.desc
                                        font.pixelSize: Appearance.font.pixelSize.smaller
                                        color: Appearance.colors.colSubtext
                                        elide: Text.ElideRight
                                    }
                                }

                                MaterialSymbol {
                                    visible: active
                                    text: "check_circle"
                                    iconSize: 18
                                    fill: 1
                                    color: Appearance.colors.colPrimary
                                }
                            }
                        }
                    }
                }

                // Quick Direction Row (when Extend is active)
                RowLayout {
                    Layout.fillWidth: true
                    visible: Displays.hasExternalMonitor
                    spacing: 5

                    Repeater {
                        model: [
                            { dir: "left",  icon: "west",  label: Translation.tr("Left") },
                            { dir: "right", icon: "east",  label: Translation.tr("Right") },
                            { dir: "above", icon: "north", label: Translation.tr("Top") },
                            { dir: "below", icon: "south", label: Translation.tr("Down") }
                        ]

                        delegate: RippleButton {
                            required property var modelData
                            readonly property bool curDir: Displays.projectionMode === "extend" && (Config.options.displays.direction ?? "left") === modelData.dir
                            Layout.fillWidth: true
                            implicitHeight: 30
                            buttonRadius: 15
                            toggled: curDir
                            colBackground: CF.ColorUtils.transparentize(Appearance.colors.colLayer1, 0.35)
                            colBackgroundHover: Appearance.colors.colLayer1Hover
                            colBackgroundToggled: Appearance.colors.colSecondaryContainer
                            onClicked: Displays.setDirection(modelData.dir)

                            contentItem: RowLayout {
                                anchors.centerIn: parent
                                spacing: 4
                                MaterialSymbol {
                                    text: modelData.icon
                                    iconSize: 14
                                    color: curDir ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnSurface
                                }
                                StyledText {
                                    text: modelData.label
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    font.weight: curDir ? Font.Bold : Font.Medium
                                    color: curDir ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnSurface
                                }
                            }
                        }
                    }
                }

                // Clamshell quick toggle + Open full dashboard
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    RippleButton {
                        Layout.fillWidth: true
                        implicitHeight: 34
                        buttonRadius: 17
                        toggled: Config.options.displays.clamshell
                        colBackground: CF.ColorUtils.transparentize(Appearance.colors.colLayer1, 0.35)
                        colBackgroundToggled: Appearance.colors.colSecondaryContainer
                        onClicked: Config.options.displays.clamshell = !Config.options.displays.clamshell

                        contentItem: RowLayout {
                            anchors.centerIn: parent
                            spacing: 6
                            MaterialSymbol {
                                text: Config.options.displays.clamshell ? "laptop_mac" : "laptop_windows"
                                iconSize: 16
                                color: Config.options.displays.clamshell ? Appearance.colors.colPrimary : Appearance.colors.colSubtext
                            }
                            StyledText {
                                text: Config.options.displays.clamshell ? Translation.tr("Lid close: TV only") : Translation.tr("Lid close: Off")
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                font.weight: Font.Medium
                                color: Appearance.colors.colOnSurface
                            }
                        }
                    }

                    RippleButton {
                        visible: Displays.hasExternalMonitor
                        implicitHeight: 34
                        implicitWidth: fullRow.implicitWidth + 20
                        buttonRadius: 17
                        colBackground: Appearance.colors.colPrimary
                        colBackgroundHover: Appearance.colors.colPrimaryHover
                        onClicked: {
                            GlobalStates.displayProjectOpen = false;
                            GlobalStates.dashboardPage = 5;
                            GlobalStates.settingsOpen = true;
                        }

                        contentItem: RowLayout {
                            id: fullRow
                            anchors.centerIn: parent
                            spacing: 5
                            StyledText {
                                text: Translation.tr("Displays")
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                font.weight: Font.Bold
                                color: Appearance.colors.colOnPrimary
                            }
                            MaterialSymbol {
                                text: "arrow_forward"
                                iconSize: 15
                                color: Appearance.colors.colOnPrimary
                            }
                        }
                    }
                }
            }
        }
    }
}
