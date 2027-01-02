import QtQuick
import "../../services"

QtObject {
    id: actions
    signal dismiss()
    readonly property var items: [
        {
            id: "lock",
            name: "Lock Screen",
            iconKey: "lock",
            isUrgent: false,
            exec: function() {
                actions.dismiss()
                PowerService.lock()
            }
        },
        {
            id: "suspend",
            name: "Suspend",
            iconKey: "suspend",
            isUrgent: false,
            exec: function() {
                actions.dismiss()
                PowerService.suspend()
            }
        },
        {
            id: "logout",
            name: "Log Out",
            iconKey: "logout",
            isUrgent: false,
            exec: function() {
                actions.dismiss()
                PowerService.logout()
            }
        },
        {
            id: "restart",
            name: "Restart",
            iconKey: "reboot",
            isUrgent: true,
            exec: function() {
                actions.dismiss()
                PowerService.reboot()
            }
        },
        {
            id: "shutdown",
            name: "Shut Down",
            iconKey: "power",
            isUrgent: true,
            exec: function() {
                actions.dismiss()
                PowerService.shutdown()
            }
        }
    ]
}
