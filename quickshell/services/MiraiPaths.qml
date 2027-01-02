pragma Singleton
import QtQuick
import Quickshell

QtObject {
    readonly property string home: Quickshell.env("HOME")
    readonly property string config: Quickshell.env("XDG_CONFIG_HOME") || home + "/.config"
    readonly property string data: Quickshell.env("XDG_DATA_HOME") || home + "/.local/share"
    readonly property string cache: Quickshell.env("XDG_CACHE_HOME") || home + "/.cache"
}
