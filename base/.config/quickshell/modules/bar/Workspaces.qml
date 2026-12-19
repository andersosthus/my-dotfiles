import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import qs.theme

RowLayout {
    id: root
    spacing: 6

    // The screen this bar lives on; only its workspaces are shown.
    required property ShellScreen screen

    Repeater {
        // Live-updating model of Hyprland workspaces.
        model: Hyprland.workspaces

        Rectangle {
            id: ws
            required property var modelData

            // Hidden delegates take no space in a RowLayout. A binding (rather
            // than filtering the model) keeps this live when a workspace is
            // moved to another monitor.
            visible: ws.modelData.monitor?.name === root.screen?.name

            // Per-monitor position (1, 2, 3…) instead of the real workspace id:
            // 1 + the number of regular workspaces on this monitor with a lower id.
            // Special workspaces (negative ids) aren't numbered and keep their name.
            readonly property int displayIndex: {
                const id = ws.modelData.id;
                if (id < 0)
                    return -1;
                const mon = ws.modelData.monitor?.name;
                return 1 + Hyprland.workspaces.values.filter(w => w.id > 0 && w.id < id && w.monitor?.name === mon).length;
            }

            implicitWidth: Math.max(24, label.implicitWidth + 12)
            implicitHeight: 20
            radius: Theme.rounding / 2

            // focused = on the focused monitor; active = visible on its monitor
            color: ws.modelData.focused ? Theme.blue : ws.modelData.active ? Theme.bgHighlight : "transparent"

            Text {
                id: label
                anchors.centerIn: parent
                text: ws.displayIndex > 0 ? ws.displayIndex : ws.modelData.name
                color: ws.modelData.focused ? Theme.bg : Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 1
            }

            MouseArea {
                anchors.fill: parent
                onClicked: {
                    if (Hyprland.usingLua)
                        Hyprland.dispatch(`hl.dsp.focus({ workspace = ${ws.modelData.id} })`);
                    else
                        Hyprland.dispatch("workspace " + ws.modelData.id);
                }
            }
        }
    }
}
