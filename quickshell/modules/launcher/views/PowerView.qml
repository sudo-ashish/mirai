pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import "../../../components"
import "../../../services"
import "../../../theme"

Item {
    id: pane
    required property var launcher
    anchors.fill: parent
    visible: pane.launcher.currentView === "power"

    Row {
        anchors.centerIn: parent
        spacing: 18

        Repeater {
            model: pane.launcher.powerActions

            Item {
                id: powerActionBtn
                required property var modelData
                required property int index

                readonly property bool isActive: (pane.launcher.currentView === "power") && (pane.launcher.powerIndex === index)

                width: 68
                height: 68

                readonly property var selectedShapePool: ["gem", "oval", "pill", "square", "arrow", "sunny"]
                property string activeRandomShape: "gem"

                function pickNewRandomShape() {
                    var pool = selectedShapePool
                    var nextShape = pool[Math.floor(Math.random() * pool.length)]
                    if (nextShape === activeRandomShape && pool.length > 1) {
                        nextShape = pool[(pool.indexOf(nextShape) + 1 + Math.floor(Math.random() * (pool.length - 1))) % pool.length]
                    }
                    activeRandomShape = nextShape
                }

                onIsActiveChanged: {
                    if (isActive) {
                        pickNewRandomShape()
                        bounceAnim.restart()
                    }
                }

                Component.onCompleted: {
                    if (isActive) {
                        pickNewRandomShape()
                    }
                }

                readonly property var m3ShapePaths: ({
                    "cookie4": "M69.7 69.7C64.8 74.5 57.3 76.7 49.8 73.5C48.7 73 47.6 72.5 46.5 72.1C42.4 70.3 37.7 70.3 33.5 72.1C32.5 72.6 31.4 73 30.3 73.5C15.3 80 0 64.8 6.5 49.7C7 48.7 7.5 47.6 7.9 46.5C9.7 42.3 9.7 37.7 7.9 33.5C7.5 32.4 7 31.4 6.5 30.3C0 15.3 15.2 0 30.3 6.5C31.4 7 32.4 7.5 33.5 7.9C37.7 9.7 42.4 9.7 46.5 7.9C47.6 7.4 48.6 7 49.7 6.5C64.7 0 80 15.2 73.5 30.3C73 31.3 72.6 32.4 72.1 33.5C70.3 37.7 70.3 42.3 72.1 46.5C72.6 47.6 73 48.6 73.5 49.7C76.8 57.2 74.6 64.8 69.7 69.7Z",
                    "gem": "M40 80C39.3 80 38.7 80 38 79.9C34.8 79.6 31.8 78.2 25.7 75.4C20.8 73.1 15.9 70.9 10.9 68.6C4.2 65.5 0.3 58.4 1.4 51.1C2.5 43.5 3.6 35.9 4.7 28.3C5.4 23.4 8.1 19 12.2 16.1C18.2 11.8 24.2 7.5 30.2 3.2C33.1 1.1 36.6 0 40.1 0C43.6 0 47.1 1.1 50 3.2C56 7.5 62 11.9 68 16.2C72 19.1 74.7 23.6 75.4 28.5C76.5 36.1 77.5 43.6 78.6 51.2C79.7 58.5 75.8 65.7 69 68.7C64.1 71 59.1 73.2 54.2 75.4C48.1 78.2 45.1 79.6 41.9 79.9C41.3 80 40.6 80 40 80Z",
                    "oval": "M72.7 7.3C75.4 10 77.3 13.6 78.2 17.8C80 26.3 77.7 36.7 71.8 46.8C65.9 56.9 56.9 65.9 46.8 71.8C36.7 77.7 26.3 80 17.8 78.2C9.4 76.4 3.6 70.6 1.8 62.2C0 53.7 2.3 43.3 8.2 33.2C14.1 23.1 23.1 14.1 33.2 8.2C43.3 2.3 53.7 0 62.2 1.8C66.4 2.7 70 4.6 72.7 7.3Z",
                    "pill": "M69.9 10.1C75.2 15.5 78.8 22.7 79.6 30.7C79.8 31.9 79.9 33.1 80 34.3C79.9 43.5 76.2 52.4 69.7 58.9C66.1 62.5 62.5 66.1 58.9 69.7C52.4 76.2 43.5 79.9 34.3 80C33.1 79.9 31.9 79.8 30.7 79.6C14.7 78 2 65.3 0.4 49.3C0.2 48.1 0.1 46.9 0 45.7C0.1 36.5 3.8 27.6 10.3 21.1C13.9 17.5 17.5 13.9 21.1 10.3C27.6 3.8 36.5 0.1 45.7 0C46.9 0.1 48.1 0.2 49.3 0.4C57.3 1.2 64.5 4.8 69.9 10.1Z",
                    "square": "M73 73C68.6 77.3 62.6 80 56 80C45.3 80 34.7 80 24 80C10.7 80 0 69.3 0 56C0 45.3 0 34.7 0 24C0 10.7 10.7 0 24 0C34.7 0 45.3 0 56 0C69.3 0 80 10.7 80 24C80 34.7 80 45.3 80 56C80 62.6 77.3 68.6 73 73Z",
                    "arrow": "M40 66.9C38.3 66.9 36.7 67.1 35.1 67.5C30.8 68.4 26.5 69.4 22.2 70.3C9.8 73.1 0 59.6 6.5 48.6C8.9 44.5 11.4 40.3 13.8 36.2C25.4 16.5 31.3 6.7 39.9 6.7C48.6 6.7 54.4 16.5 66.1 36.1C68.5 40.1 70.9 44.2 73.3 48.2C80 59.5 69.9 73.3 57.1 70.4C53 69.4 48.9 68.5 44.8 67.5C43.2 67.1 41.6 67 40 66.9Z",
                    "sunny": "M79.8 40C79.8 41.4 79.3 42.9 78.3 44C76.2 46.4 74.2 48.8 72.2 51.2C71.3 52.2 70.8 53.4 70.7 54.7C70.5 57.8 70.2 60.9 70 64C69.7 67.1 67.3 69.5 64.3 69.7C61.2 70 58.1 70.2 54.9 70.5C53.6 70.6 52.4 71.1 51.4 71.9C49 74 46.7 76 44.3 78C42 80 38.5 80 36.2 78C33.8 76 31.5 74 29.1 71.9C28.1 71.1 26.9 70.6 25.5 70.5C22.4 70.2 19.3 70 16.2 69.7C13.2 69.5 10.8 67.1 10.5 64C10.3 60.9 10 57.8 9.8 54.7C9.7 53.4 9.1 52.2 8.3 51.2C6.3 48.8 4.3 46.4 2.2 44C0.2 41.7 0.2 38.3 2.2 36C4.3 33.6 6.3 31.2 8.3 28.8C9.1 27.8 9.7 26.6 9.8 25.3C10 22.2 10.3 19.1 10.5 16C10.8 12.9 13.2 10.5 16.2 10.3C19.3 10 22.4 9.8 25.5 9.5C26.9 9.4 28.1 8.9 29.1 8.1C31.5 6 33.8 4 36.2 2C38.5 0 42 0 44.3 2C46.7 4 49 6 51.4 8.1C52.4 8.9 53.6 9.4 54.9 9.5C58.1 9.8 61.2 10 64.3 10.3C67.3 10.5 69.7 12.9 70 16C70.2 19.1 70.5 22.2 70.7 25.3C70.8 26.6 71.3 27.8 72.2 28.8C74.2 31.2 76.2 33.6 78.3 36C79.3 37.1 79.8 38.6 79.8 40Z"
                })

                readonly property string currentSvgPath: isActive ? m3ShapePaths[activeRandomShape] : m3ShapePaths["cookie4"]

                MouseArea {
                    id: powerBtnMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: pane.launcher.powerIndex = powerActionBtn.index
                    onClicked: powerActionBtn.modelData.exec()
                }

                Item {
                    id: buttonContent
                    width: 80
                    height: 80
                    anchors.centerIn: parent

                    scale: powerActionBtn.isActive ? 1.14 : (powerBtnMouse.containsMouse ? 1.05 : 1.00)
                    rotation: powerActionBtn.isActive ? ((powerActionBtn.index % 2 === 0) ? 5 : -5) : 0

                    Behavior on scale {
                        NumberAnimation { duration: Motion.springDuration; easing.type: Easing.OutBack; easing.overshoot: Motion.springOvershoot }
                    }
                    Behavior on rotation {
                        NumberAnimation { duration: Motion.short4; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                    }

                    SequentialAnimation {
                        id: bounceAnim
                        NumberAnimation {
                            target: buttonContent
                            property: "scale"
                            from: 0.80
                            to: 1.04
                            duration: Motion.short3
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Motion.emphasizedDecelerateCurve
                        }
                        NumberAnimation {
                            target: buttonContent
                            property: "scale"
                            to: 0.98
                            duration: Motion.short2
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Motion.emphasizedCurve
                        }
                    }

                    Shape {
                        id: shapeBg
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer

                        ShapePath {
                            id: shapePath
                            strokeWidth: 0
                            strokeColor: "transparent"

                            fillColor: {
                                if (powerActionBtn.isActive) {
                                    return powerActionBtn.modelData.isUrgent ? ThemeService.danger : ThemeService.accent
                                }
                                if (powerBtnMouse.containsMouse) {
                                    return powerActionBtn.modelData.isUrgent
                                        ? ThemeService.withAlpha(ThemeService.danger, 0.36)
                                        : ThemeService.withAlpha(ThemeService.accent, 0.34)
                                }
                                return powerActionBtn.modelData.isUrgent
                                    ? ThemeService.withAlpha(ThemeService.danger, 0.22)
                                    : ThemeService.withAlpha(ThemeService.accent, 0.20)
                            }

                            Behavior on fillColor { ColorAnimation { duration: 180 } }

                            PathSvg {
                                path: powerActionBtn.currentSvgPath
                            }
                        }
                    }

                    MiraiIcon {
                        anchors.centerIn: parent
                        name: powerActionBtn.modelData.iconKey
                        // Filter a larger glyph texture as the button rotates and scales.
                        // The software renderer draws the transformed text directly.
                        readonly property int rasterScale: 3
                        size: 30 * rasterScale
                        scale: (powerActionBtn.isActive ? 1.2 : 1.0) / rasterScale
                        layer.enabled: pane.visible && GraphicsInfo.api !== GraphicsInfo.Software
                        layer.smooth: true
                        layer.mipmap: true
                        color: powerActionBtn.isActive
                            ? (ThemeService.accentForeground || ThemeService.bgDarker)
                            : (powerActionBtn.modelData.isUrgent ? ThemeService.danger : ThemeService.accent)

                        Behavior on scale {
                            NumberAnimation { duration: 180; easing.type: Easing.OutBack }
                        }
                        Behavior on color { ColorAnimation { duration: 180 } }
                    }
                }
            }
        }
    }
}
