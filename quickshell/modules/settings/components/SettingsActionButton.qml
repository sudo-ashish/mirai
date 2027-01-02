import QtQuick
import "../../../components"

ActionButton {
    activeFocusOnTab: interactive
    Keys.onReturnPressed: if (interactive) clicked()
    Keys.onSpacePressed: if (interactive) clicked()
    border.width: activeFocus ? 2 : 1
}
