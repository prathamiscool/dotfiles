import QtQuick
import qs
import qs.modules.common
import qs.modules.common.functions

Rectangle {
    id: root
    required property var widget
    property bool blurred: Config.options.background.widgets.blurWidgets
    property bool shadowed: Config.options.background.widgets.shadow
    property color tint: Appearance.colors.colCompPrimaryContainer
    property real tintOpacity: 0.55
    property color glassBorder: Appearance.colors.colCompPrimary
    property bool glass: true
    readonly property bool glassActive: root.glass && Config.options.background.widgets.glass.enable

    radius: Appearance.rounding?.verylarge ?? 30
    property real fadeRatio: GlobalStates.stripeShaderFade
    color: root.glassActive ? "transparent" : root.tint
    border.width: root.glassActive ? 1 : 0
    border.color: root.glassActive ? ColorUtils.transparentize(root.glassBorder, 0.45) : "transparent"

    StyledRectangularShadow {
        target: root
        z: -2
        visible: root.shadowed
    }

    FrostedGlass {
        z: -1
        anchors.fill: parent
        blurSource: root.widget.wallpaperItem
        cardRadius: root.radius
        preferLocalTint: true
        tint: ColorUtils.mix(root.tint, Appearance.colors.colLayer0, 0.22)
        tintOpacity: 0.40
        opacity: 0.50 - 0.14 * root.fadeRatio
        trackX: root.widget.x + root.x
        trackY: root.widget.y + root.y
        visible: root.glassActive
    }

    ShaderEffect {
        id: stripeFlow
        z: -1
        anchors.fill: parent
        visible: root.fadeRatio > 0.002 && width > 0 && height > 0
        blending: true

        property real time: GlobalStates.stripeShaderTime
        property real fade: root.fadeRatio
        property real audioEnergy: GlobalStates.stripeAudioEnergy
        property real audioBeat: GlobalStates.stripeAudioBeat
        property real audioCentroid: GlobalStates.stripeAudioCentroid
        property real effectStyle: GlobalStates.shaderWallEffect
        property real rainbowMix: GlobalStates.shaderWallRainbow
        property vector4d audioBands: GlobalStates.stripeAudioBands
        property vector4d radii: Qt.vector4d(root.radius, root.radius, root.radius, root.radius)
        property vector2d size: Qt.vector2d(width, height)
        property vector2d screenPos: Qt.vector2d((root.widget?.x ?? 0) + root.x, (root.widget?.y ?? 0) + root.y)
        property color baseColor: root.tint
        property color color1: GlobalStates.shaderWallColor1
        property color color2: GlobalStates.shaderWallColor2
        property color color3: GlobalStates.shaderWallColor3

        fragmentShader: Qt.resolvedUrl("shaders/stripeMesh.frag.qsb")
    }

    FastBlurred {
        z: -1
        anchors.fill: parent
        anchors.margins: root.blurred ? -1 : 0
        blurSource: root.widget.wallpaperItem
        cardRadius: root.radius + (root.blurred ? 1 : 0)
        tint: root.tint
        tintOpacity: root.tintOpacity
        trackX: root.widget.x + root.x
        trackY: root.widget.y + root.y
        visible: root.blurred && !(root.glass && Config.options.background.widgets.glass.enable)
    }
}
