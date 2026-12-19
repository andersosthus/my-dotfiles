import QtQuick
import qs.theme
import qs.services

// Hidden without an adapter. Shows the connected device (or a count when
// several are), dimmed when nothing is connected or bluetooth is off.
// Click = bluetooth popup (power, scan, pair/connect).
BarLabel {
    id: root

    readonly property var connected: BluetoothState.connected
    readonly property string deviceName: connected.length === 1 ? connected[0].name : ""

    visible: BluetoothState.available
    text: !BluetoothState.enabled ? "󰂲"
        : connected.length === 0 ? "󰂯"
        : connected.length > 1 ? "󰂱 " + connected.length
        : "󰂱 " + (deviceName.length > 16 ? deviceName.slice(0, 15) + "…" : deviceName)
    color: popup.visible ? Theme.blue : connected.length > 0 ? Theme.fg : Theme.fgDim

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: popup.toggle()
    }

    BluetoothPopup {
        id: popup
        anchorItem: root
    }
}
