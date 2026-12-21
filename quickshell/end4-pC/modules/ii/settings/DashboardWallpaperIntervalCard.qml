import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets

DashboardCard {
    id: root

    property string title: Translation.tr("Change every")
    property string icon: "timer"
    property var tileShape: MaterialShape.Shape.Gem

    readonly property int intervalMs: Config.options.wallpaperSelector.changeInterval ?? 0
    property string unit: (intervalMs > 0 && intervalMs % 60000 !== 0) ? "sec" : "min"

    tint: Appearance.colors.colPrimaryContainer

    function displayValue() {
        if (intervalMs <= 0) return "0";
        return unit === "sec"
            ? String(Math.max(5, Math.round(intervalMs / 1000)))
            : String(Math.max(1, Math.round(intervalMs / 60000)));
    }

    function commitInput() {
        const raw = parseInt(inputField.text, 10);
        if (isNaN(raw) || raw <= 0) {
            Config.options.wallpaperSelector.changeInterval = 0;
            inputField.text = "0";
            return;
        }
        if (unit === "sec") {
            const clamped = Math.max(5, raw);
            Config.options.wallpaperSelector.changeInterval = clamped * 1000;
            inputField.text = String(clamped);
        } else {
            const clamped = Math.max(1, raw);
            Config.options.wallpaperSelector.changeInterval = clamped * 60000;
            inputField.text = String(clamped);
        }
    }

    onIntervalMsChanged: {
        if (intervalMs > 0) {
            unit = (intervalMs % 60000 !== 0) ? "sec" : "min";
        }
        if (!inputField.activeFocus) inputField.text = displayValue();
    }

    Component.onCompleted: inputField.text = displayValue()

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            MaterialShapeWrappedMaterialSymbol {
                shape: root.tileShape
                text: root.icon
                iconSize: 22
                fill: 1
                padding: 9
                color: Appearance.colors.colPrimary
                colSymbol: Appearance.colors.colOnPrimary
            }

            StyledText {
                Layout.fillWidth: true
                text: root.title
                font.pixelSize: Appearance.font.pixelSize.normal
                font.weight: Font.DemiBold
                color: Appearance.colors.colOnPrimaryContainer
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }
        }

        Item { Layout.fillHeight: true }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 38
                radius: 19
                color: Qt.rgba(1, 1, 1, 0.14)
                border.width: inputField.activeFocus ? 2 : 0
                border.color: Appearance.colors.colPrimary

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.IBeamCursor
                    onClicked: {
                        inputField.forceActiveFocus();
                        inputField.selectAll();
                    }
                }

                TextInput {
                    id: inputField
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    horizontalAlignment: TextInput.AlignHCenter
                    validator: IntValidator { bottom: 0; top: 99999 }
                    font.pixelSize: Appearance.font.pixelSize.normal
                    font.weight: Font.DemiBold
                    font.family: Appearance.font.family.main
                    color: Appearance.colors.colOnPrimaryContainer
                    selectionColor: Appearance.colors.colPrimary
                    onActiveFocusChanged: {
                        if (root.pager) root.pager.editingText = activeFocus;
                        if (!activeFocus) root.commitInput();
                    }
                    onAccepted: {
                        root.commitInput();
                        focus = false;
                        root.pager?.forceActiveFocus();
                    }
                    Keys.onEscapePressed: {
                        text = root.displayValue();
                        focus = false;
                        root.pager?.forceActiveFocus();
                    }
                }
            }

            RippleButton {
                implicitWidth: 46
                implicitHeight: 38
                buttonRadius: 19
                colBackground: Qt.rgba(1, 1, 1, 0.18)
                colBackgroundHover: Qt.rgba(1, 1, 1, 0.30)
                onClicked: {
                    root.unit = (root.unit === "sec") ? "min" : "sec";
                    inputField.text = root.displayValue();
                }
                contentItem: StyledText {
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: root.unit
                    font.pixelSize: Appearance.font.pixelSize.small
                    font.weight: Font.Bold
                    color: Appearance.colors.colOnPrimaryContainer
                }
            }

            RippleButton {
                implicitWidth: 38
                implicitHeight: 38
                buttonRadius: 19
                colBackground: Appearance.colors.colPrimary
                colBackgroundHover: Appearance.colors.colPrimaryHover
                onClicked: {
                    root.commitInput();
                    inputField.focus = false;
                    root.pager?.forceActiveFocus();
                }
                contentItem: Item {
                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: "check"
                        iconSize: 18
                        color: Appearance.colors.colOnPrimary
                    }
                }
            }
        }
    }
}
