import QtQuick
import QtQuick.Layouts
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets

DashboardCard {
    id: root

    tint: Appearance.colors.colPrimaryContainer

    readonly property string rawMode: Config.options.appearance.shaderWallpaper.mode ?? "off"
    readonly property bool isOn: rawMode === "on" || rawMode === "always"
    readonly property int effect: Config.options.appearance.shaderWallpaper.effect ?? 0
    readonly property string palette: Config.options.appearance.shaderWallpaper.palette ?? "auto"
    readonly property bool useExtraPreviewColors: !isOn && GlobalStates.musicShaderMode === "extraTrippy"
    readonly property real previewRainbow: (!useExtraPreviewColors && palette === "rainbow") ? 1.0 : 0.0
    readonly property color previewColor1: useExtraPreviewColors ? Appearance.colors.colCompPrimary : GlobalStates.paletteColor(palette, 0)
    readonly property color previewColor2: useExtraPreviewColors ? Appearance.colors.colCompSecondary : GlobalStates.paletteColor(palette, 1)
    readonly property color previewColor3: useExtraPreviewColors ? Appearance.colors.colCompTertiary : GlobalStates.paletteColor(palette, 2)

    property real previewTime: 1.0
    Timer {
        interval: 33
        repeat: true
        running: GlobalStates.settingsOpen && (root.pager?.currentPage === 1)
        onTriggered: root.previewTime += 0.035
    }

    readonly property var effectModels: [
        { id: 0, name: Translation.tr("Liquid") },
        { id: 1, name: Translation.tr("Nebula") },
        { id: 2, name: Translation.tr("Prism") },
        { id: 3, name: Translation.tr("Ripples") },
        { id: 4, name: Translation.tr("Lava") }
    ]

    readonly property var paletteModels: [
        { id: "auto",    label: Translation.tr("Auto"),    c1: Appearance.colors.colCompPrimary, c2: Appearance.colors.colCompSecondary, c3: Appearance.colors.colCompTertiary },
        { id: "rainbow", label: Translation.tr("Rainbow"), c1: "#ff3b6b", c2: "#00f5d4", c3: "#ffd166" },
        { id: "cyber",   label: Translation.tr("Cyber"),   c1: GlobalStates.paletteColor("cyber", 0),   c2: GlobalStates.paletteColor("cyber", 1),   c3: GlobalStates.paletteColor("cyber", 2) },
        { id: "solar",   label: Translation.tr("Solar"),   c1: GlobalStates.paletteColor("solar", 0),   c2: GlobalStates.paletteColor("solar", 1),   c3: GlobalStates.paletteColor("solar", 2) },
        { id: "ocean",   label: Translation.tr("Ocean"),   c1: GlobalStates.paletteColor("ocean", 0),   c2: GlobalStates.paletteColor("ocean", 1),   c3: GlobalStates.paletteColor("ocean", 2) },
        { id: "vapor",   label: Translation.tr("Vapor"),   c1: GlobalStates.paletteColor("vapor", 0),   c2: GlobalStates.paletteColor("vapor", 1),   c3: GlobalStates.paletteColor("vapor", 2) },
        { id: "emerald", label: Translation.tr("Emerald"), c1: GlobalStates.paletteColor("emerald", 0), c2: GlobalStates.paletteColor("emerald", 1), c3: GlobalStates.paletteColor("emerald", 2) },
        { id: "crimson", label: Translation.tr("Crimson"), c1: GlobalStates.paletteColor("crimson", 0), c2: GlobalStates.paletteColor("crimson", 1), c3: GlobalStates.paletteColor("crimson", 2) },
        { id: "rose",    label: Translation.tr("Rose"),    c1: GlobalStates.paletteColor("rose", 0),    c2: GlobalStates.paletteColor("rose", 1),    c3: GlobalStates.paletteColor("rose", 2) }
    ]

    function selectEffect(effId) {
        Config.options.appearance.shaderWallpaper.effect = effId;
    }

    function selectPalette(palId) {
        Config.options.appearance.shaderWallpaper.palette = palId;
        if (!root.isOn) Config.options.appearance.shaderWallpaper.mode = "on";
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 12

        // Left: Title + Off / On selector + Palette swatches
        ColumnLayout {
            Layout.fillWidth: false
            Layout.minimumWidth: 276
            Layout.preferredWidth: 276
            Layout.maximumWidth: 276
            Layout.fillHeight: true
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                MaterialSymbol {
                    text: "flare"
                    iconSize: 20
                    fill: 1
                    color: (root.isOn || GlobalStates.musicShaderMode === "extraTrippy") ? Appearance.colors.colPrimary : Appearance.colors.colOnPrimaryContainer
                }

                StyledText {
                    Layout.fillWidth: true
                    text: Translation.tr("Shader wallpaper")
                    font.pixelSize: Appearance.font.pixelSize.normal
                    font.weight: Font.DemiBold
                    color: Appearance.colors.colOnPrimaryContainer
                    elide: Text.ElideRight
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: [
                        { id: "off", label: Translation.tr("Off") },
                        { id: "on",  label: Translation.tr("On") }
                    ]

                    delegate: RippleButton {
                        required property var modelData
                        readonly property bool active: modelData.id === "on" ? root.isOn : !root.isOn

                        Layout.fillWidth: true
                        implicitHeight: 30
                        leftPadding: 6
                        rightPadding: 6
                        buttonRadius: 15
                        toggled: active
                        colBackground: Qt.rgba(1, 1, 1, 0.12)
                        colBackgroundHover: Qt.rgba(1, 1, 1, 0.24)
                        colBackgroundToggled: Appearance.colors.colPrimary
                        colBackgroundToggledHover: Appearance.colors.colPrimaryHover
                        onClicked: Config.options.appearance.shaderWallpaper.mode = modelData.id

                        contentItem: StyledText {
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: modelData.label
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            font.weight: active ? Font.Bold : Font.Medium
                            color: active ? Appearance.colors.colOnPrimary : Appearance.colors.colOnPrimaryContainer
                        }
                    }
                }
            }

            // Palette Swatches Row
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                Repeater {
                    model: root.paletteModels

                    delegate: Item {
                        required property var modelData
                        readonly property bool selected: root.palette === modelData.id

                        Layout.fillWidth: true
                        implicitHeight: 22

                        Rectangle {
                            anchors.centerIn: parent
                            width: 18
                            height: 18
                            radius: 9
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: modelData.c1 }
                                GradientStop { position: 0.5; color: modelData.c2 }
                                GradientStop { position: 1.0; color: modelData.c3 }
                            }
                            border.width: selected ? 2.5 : 1
                            border.color: selected ? Appearance.colors.colOnPrimaryContainer : Qt.rgba(1, 1, 1, 0.35)
                            scale: swHover.containsMouse ? 1.18 : 1.0
                            Behavior on scale { NumberAnimation { duration: 120 } }
                        }

                        MouseArea {
                            id: swHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.selectPalette(modelData.id)
                        }
                    }
                }
            }
        }

        // Right: 5 live animated shader effect preview tiles
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 700
            Layout.fillHeight: true
            spacing: 8

            Repeater {
                model: root.effectModels

                delegate: Item {
                    required property var modelData
                    readonly property bool selected: root.effect === modelData.id && (root.isOn || GlobalStates.musicShaderMode === "trippy" || GlobalStates.musicShaderMode === "extraTrippy")

                    Layout.fillWidth: true
                    Layout.preferredWidth: 100
                    Layout.fillHeight: true

                    Rectangle {
                        anchors.fill: parent
                        radius: 14
                        color: "#080b14"
                        clip: true

                        ShaderEffect {
                            anchors.fill: parent
                            property real time: root.previewTime
                            property real fade: 1.0
                            property real audioEnergy: 0.35
                            property real audioBeat: 0.15
                            property real audioCentroid: 0.5
                            property real effectStyle: modelData.id
                            property real rainbowMix: root.previewRainbow
                            property vector4d audioBands: Qt.vector4d(0.25, 0.45, 0.40, 0.25)
                            property vector4d radii: Qt.vector4d(14, 14, 14, 14)
                            property vector2d size: Qt.vector2d(width, height)
                            property vector2d screenPos: Qt.vector2d(modelData.id * 90, 0)
                            property color baseColor: Appearance.colors.colCompPrimaryContainer
                            property color color1: root.previewColor1
                            property color color2: root.previewColor2
                            property color color3: root.previewColor3

                            fragmentShader: Qt.resolvedUrl("../../common/widgets/shaders/stripeMesh.frag.qsb")
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 24
                            color: Qt.rgba(0, 0, 0, 0.48)

                            StyledText {
                                anchors.centerIn: parent
                                text: modelData.name
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                font.weight: selected ? Font.Bold : Font.Medium
                                color: selected ? Appearance.colors.colPrimary : "white"
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: 14
                            color: "transparent"
                            border.width: selected ? 2.5 : (fxHover.containsMouse ? 1.5 : 1)
                            border.color: selected ? Appearance.colors.colPrimary : Qt.rgba(1, 1, 1, 0.22)
                        }

                        MouseArea {
                            id: fxHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.selectEffect(modelData.id)
                        }
                    }
                }
            }
        }
    }
}
