import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.modules.common
import qs.modules.common.widgets

Scope {
    Variants {
        model: Displays.identifying ? Quickshell.screens : []

        PanelWindow {
            id: idWin
            required property var modelData
            screen: modelData
            color: "transparent"
            exclusiveZone: 0
            WlrLayershell.namespace: "quickshell:displayIdentify"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            anchors {
                bottom: true
                left: true
            }
            margins {
                bottom: 38
                left: 38
            }
            implicitWidth: pill.implicitWidth
            implicitHeight: pill.implicitHeight

            readonly property int screenNum: {
                for (let i = 0; i < Displays.allMonitors.length; i++) {
                    if (Displays.allMonitors[i].name === modelData.name) return i + 1;
                }
                return 1;
            }
            readonly property var monObj: Displays.allMonitors.find(m => m.name === modelData.name) ?? null

            Rectangle {
                id: pill
                implicitWidth: row.implicitWidth + 36
                implicitHeight: row.implicitHeight + 24
                radius: Appearance.rounding.large
                color: Appearance.colors.colPrimaryContainer
                border.width: 2
                border.color: Appearance.colors.colPrimary

                RowLayout {
                    id: row
                    anchors.centerIn: parent
                    spacing: 16

                    StyledText {
                        text: String(idWin.screenNum)
                        font.pixelSize: 44
                        font.weight: Font.Black
                        color: Appearance.colors.colPrimary
                    }

                    ColumnLayout {
                        spacing: 2
                        StyledText {
                            text: `${modelData.name} • ${idWin.monObj?.model ?? modelData.name}`
                            font.pixelSize: Appearance.font.pixelSize.large
                            font.weight: Font.Bold
                            color: Appearance.colors.colOnPrimaryContainer
                        }
                        StyledText {
                            text: `${idWin.monObj?.width ?? modelData.width}×${idWin.monObj?.height ?? modelData.height} @ ${Math.round(idWin.monObj?.refreshRate ?? 60)}Hz`
                            font.pixelSize: Appearance.font.pixelSize.normal
                            color: Appearance.colors.colOnPrimaryContainer
                        }
                    }
                }
            }
        }
    }
}
