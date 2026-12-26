pragma Singleton
import QtQuick

QtObject {
    id: root

    // =========================================================================
    // Material Design 3 (M3) Motion Duration Tokens (ms)
    // =========================================================================
    readonly property int short2: 100
    readonly property int short3: 150
    readonly property int short4: 200

    readonly property int medium1: 250
    readonly property int medium2: 300
    readonly property int medium3: 350

    // Component Animation Defaults
    readonly property int colorDuration: short4

    // =========================================================================
    // Material Design 3 (M3) Easing Curves (Cubic Bezier Splines)
    // Format: [x1, y1, x2, y2, 1.0, 1.0] for QtQuick Easing.BezierSpline
    // =========================================================================
    readonly property var emphasizedCurve: [0.2, 0.0, 0.0, 1.0, 1.0, 1.0]
    readonly property var emphasizedDecelerateCurve: [0.05, 0.7, 0.1, 1.0, 1.0, 1.0]
    readonly property var emphasizedAccelerateCurve: [0.3, 0.0, 0.8, 0.15, 1.0, 1.0]

    readonly property var standardCurve: [0.2, 0.0, 0.0, 1.0, 1.0, 1.0]
    readonly property var standardDecelerateCurve: [0.0, 0.0, 0.2, 1.0, 1.0, 1.0]

    // =========================================================================
    // Shared Axis Y + Z Transition Parameters
    // =========================================================================
    readonly property int enterYDuration: medium2
    readonly property int exitYDuration: medium1

    readonly property int enterZDuration: medium2
    readonly property int exitZDuration: medium1
    readonly property var enterZEasing: root.emphasizedDecelerateCurve
    readonly property var exitZEasing: root.emphasizedAccelerateCurve

    readonly property int fadeThroughEnterDuration: medium1
    readonly property real enterZScaleStart: 0.92

    // Expressive Spring & Tactile Micro-Interactions
    readonly property int springDuration: 320
    readonly property real springOvershoot: 1.25
}
