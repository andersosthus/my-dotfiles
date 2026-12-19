import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import qs.theme
import qs.services

// Collapsible list of audio devices to pick the default output/input from
// (entries from Audio.outputs / Audio.inputs). The current system default
// is highlighted and checked; clicking another device makes it the default.
ColumnLayout {
    id: root

    required property var devices
    required property PwNode current
    property bool expanded: false

    visible: root.expanded
    spacing: 2

    Text {
        visible: root.devices.length === 0
        text: "No devices"
        color: Theme.fgDim
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize - 1
    }

    Repeater {
        model: root.devices

        Rectangle {
            id: item

            required property var modelData
            readonly property bool isDefault: modelData.node !== null && modelData.node === root.current

            Layout.fillWidth: true
            implicitHeight: row.implicitHeight + 12
            radius: Theme.rounding
            color: item.isDefault ? Theme.bgHighlight : itemArea.containsMouse ? Theme.bgAlt : "transparent"

            RowLayout {
                id: row
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 8

                Text {
                    Layout.preferredWidth: 16
                    text: item.isDefault ? "󰄬" : ""
                    color: Theme.blue
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                }

                Text {
                    Layout.fillWidth: true
                    text: item.modelData.name
                    wrapMode: Text.Wrap
                    color: item.isDefault ? Theme.blue : Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 1
                }
            }

            MouseArea {
                id: itemArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: item.isDefault ? Qt.ArrowCursor : Qt.PointingHandCursor
                onClicked: {
                    if (!item.isDefault)
                        Audio.select(item.modelData);
                    root.expanded = false;
                }
            }
        }
    }
}
