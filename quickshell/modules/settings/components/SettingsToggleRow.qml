import QtQuick
import "../../../theme"
import "../../../services"

SettingsRow {
    id: root

    property alias checked: toggleSwitch.checked
    signal toggled(bool checked)

    clickable: true
    onClicked: {
        root.toggled(!root.checked);
    }

    SettingsToggleSwitch {
        id: toggleSwitch
        onToggled: {
            root.toggled(!root.checked);
        }
    }
}
