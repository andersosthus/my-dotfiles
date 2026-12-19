import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.theme

// Dropdown with session actions: lock, logout, restart, shutdown.
// Anchored under `anchorItem` and grows to the right, since the button sits
// at the left screen edge; clicking outside the popup dismisses it.
PopupWindow {
    id: root

    required property Item anchorItem

    visible: false
    color: "transparent"
    implicitWidth: content.implicitWidth + Theme.padding * 2
    implicitHeight: content.implicitHeight + Theme.padding * 2

    anchor.item: root.anchorItem
    anchor.rect: Qt.rect(0, 0, root.anchorItem.width, root.anchorItem.height + 6)
    anchor.edges: Edges.Bottom | Edges.Left
    anchor.gravity: Edges.Bottom | Edges.Right

    // The compositor dismisses a grabbing popup on any outside click,
    // including on the bar widget itself. Remember when that happened so
    // the same click doesn't immediately reopen it.
    property real closedAt: 0

    // Label of the hovered button, shown under the row.
    property string hint: ""

    grabFocus: true
    onVisibleChanged: {
        if (!root.visible) {
            root.closedAt = Date.now();
            root.hint = "";
        }
    }

    function toggle(): void {
        if (root.visible)
            root.visible = false;
        else if (Date.now() - root.closedAt > 250)
            root.visible = true;
    }

    // Goes through a Process rather than Quickshell.execDetached(): the array
    // from the Repeater's model data gets matched to execDetached's
    // ProcessContext overload and arrives with an empty command.
    function run(command: var): void {
        root.visible = false;
        proc.command = Array.from(command, String);
        proc.startDetached();
    }

    Process {
        id: proc
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.rounding
        color: Theme.bg
        border.color: Theme.border
        border.width: 1

        ColumnLayout {
            id: content
            anchors.fill: parent
            anchors.margins: Theme.padding
            spacing: 8

            RowLayout {
                spacing: 8

                // Nerd Font glyphs: md-lock, md-logout, md-restart, md-power.
                Repeater {
                    model: [
                        { glyph: "\u{F033E}", label: "Lock", accent: Theme.blue, command: ["sh", "-c", "pidof hyprlock || hyprlock"] },
                        { glyph: "\u{F0343}", label: "Log out", accent: Theme.yellow, command: ["hyprctl", "dispatch", "exit"] },
                        { glyph: "\u{F0709}", label: "Restart", accent: Theme.orange, command: ["systemctl", "reboot"] },
                        { glyph: "\u{F0425}", label: "Shut down", accent: Theme.red, command: ["systemctl", "poweroff"] }
                    ]

                    Rectangle {
                        id: button

                        required property var modelData

                        Layout.preferredWidth: 44
                        Layout.preferredHeight: 44
                        radius: Theme.rounding
                        color: buttonArea.containsMouse ? button.modelData.accent : Theme.bgAlt
                        border.color: Theme.border
                        border.width: buttonArea.containsMouse ? 0 : 1

                        Text {
                            anchors.centerIn: parent
                            text: button.modelData.glyph
                            color: buttonArea.containsMouse ? Theme.bg : Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 20
                        }

                        MouseArea {
                            id: buttonArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onContainsMouseChanged: {
                                if (containsMouse)
                                    root.hint = button.modelData.label;
                                else if (root.hint === button.modelData.label)
                                    root.hint = "";
                            }
                            onClicked: root.run(button.modelData.command)
                        }
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: root.hint || " "
                color: Theme.fgDim
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 1
            }
        }
    }
}
