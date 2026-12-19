import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import qs.theme
import qs.services

// Dropdown bluetooth panel: power switch, then known and nearby devices.
// Scans while open. Click a device to connect/disconnect it, or to pair
// it if it's new. Anchored under `anchorItem`; outside click dismisses it.
PopupWindow {
    id: root

    required property Item anchorItem

    visible: false
    color: "transparent"
    implicitWidth: 340
    implicitHeight: content.implicitHeight + Theme.padding * 2

    anchor.item: root.anchorItem
    anchor.rect: Qt.rect(0, 0, root.anchorItem.width, root.anchorItem.height + 6)
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom

    // See VolumePopup: the compositor closes a grabbing popup on any outside
    // click, including the bar widget, so ignore the same click reopening it.
    property real closedAt: 0

    grabFocus: true
    onVisibleChanged: {
        if (!root.visible)
            root.closedAt = Date.now();
    }

    function toggle(): void {
        if (root.visible)
            root.visible = false;
        else if (Date.now() - root.closedAt > 250)
            root.visible = true;
    }

    // Only discover while the list is on screen.
    Binding {
        when: BluetoothState.enabled
        target: BluetoothState.adapter
        property: "discovering"
        value: root.visible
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
            spacing: 10

            // Header with on/off switch
            RowLayout {
                Layout.fillWidth: true

                SectionHeader {
                    Layout.fillWidth: true
                    text: "Bluetooth"
                }

                Label {
                    visible: BluetoothState.adapter?.discovering ?? false
                    text: "Scanning…"
                    color: Theme.fgDim
                    font.pixelSize: Theme.fontSize - 2
                }

                Label {
                    text: BluetoothState.enabled ? "󰔡" : "󰨙"
                    font.pixelSize: 20
                    color: powerToggle.containsMouse ? Theme.blue
                        : BluetoothState.enabled ? Theme.green : Theme.fgDim

                    MouseArea {
                        id: powerToggle
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: BluetoothState.setEnabled(!BluetoothState.enabled)
                    }
                }
            }

            Label {
                visible: !BluetoothState.enabled || BluetoothState.devices.length === 0
                text: BluetoothState.enabled ? "No devices found" : "Bluetooth is off"
                color: Theme.fgDim
            }

            Repeater {
                model: BluetoothState.enabled ? BluetoothState.devices : []

                DeviceRow {
                    Layout.fillWidth: true
                }
            }
        }
    }

    component DeviceRow: Rectangle {
        id: row

        required property BluetoothDevice modelData
        readonly property bool busy: modelData.pairing
            || modelData.state === BluetoothDeviceState.Connecting
            || modelData.state === BluetoothDeviceState.Disconnecting

        Layout.preferredHeight: 34
        radius: Theme.rounding - 2
        color: rowArea.containsMouse ? Theme.bgHighlight : "transparent"

        // Once a new device pairs, trust it so it reconnects by itself.
        Connections {
            target: row.modelData
            function onPairedChanged(): void {
                if (row.modelData.paired) {
                    row.modelData.trusted = true;
                    row.modelData.connect();
                }
            }
        }

        MouseArea {
            id: rowArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                const d = row.modelData;
                if (d.pairing)
                    d.cancelPair();
                else if (row.busy)
                    return;
                else if (d.connected)
                    d.disconnect();
                else if (d.paired)
                    d.connect();
                else
                    // Only "just works" pairing — there's no agent for PINs.
                    d.pair();
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 6
            anchors.rightMargin: 6
            spacing: 10

            Label {
                Layout.preferredWidth: 20
                horizontalAlignment: Text.AlignHCenter
                text: BluetoothState.glyph(row.modelData.icon)
                font.pixelSize: 16
                color: row.modelData.connected ? Theme.blue : Theme.fg
            }

            Label {
                Layout.fillWidth: true
                text: row.modelData.name
                elide: Text.ElideRight
                font.bold: row.modelData.connected
            }

            Label {
                visible: row.modelData.connected && row.modelData.batteryAvailable
                text: "󰁹 " + Math.round(row.modelData.battery * 100) + "%"
                color: Theme.fgDim
                font.pixelSize: Theme.fontSize - 2
            }

            Label {
                visible: text !== ""
                color: row.modelData.connected ? Theme.green : Theme.fgDim
                font.pixelSize: Theme.fontSize - 2
                text: row.modelData.pairing ? "Pairing…"
                    : row.modelData.state === BluetoothDeviceState.Connecting ? "Connecting…"
                    : row.modelData.state === BluetoothDeviceState.Disconnecting ? "Disconnecting…"
                    : row.modelData.connected ? "Connected"
                    : row.modelData.paired ? "Paired" : ""
            }

            // Forget (unpair) a known device.
            Label {
                visible: row.modelData.paired && !row.busy
                text: "󰆴"
                color: forgetArea.containsMouse ? Theme.red : Theme.fgDim

                MouseArea {
                    id: forgetArea
                    anchors.fill: parent
                    anchors.margins: -4
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: row.modelData.forget()
                }
            }
        }
    }

    component SectionHeader: Text {
        color: Theme.fgDim
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize - 2
        font.bold: true
        font.capitalization: Font.AllUppercase
    }

    component Label: Text {
        color: Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
    }
}
