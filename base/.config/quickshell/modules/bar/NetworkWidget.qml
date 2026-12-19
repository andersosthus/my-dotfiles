import QtQuick
import qs.theme
import qs.services

// Ethernet when a cable is connected, otherwise wifi strength + SSID.
// Click = network popup (wifi list, connect, toggle).
BarLabel {
    id: root

    readonly property string ssid: NetworkState.wifiNetwork?.name ?? ""

    text: NetworkState.mode === "wired" ? "󰈀 Wired"
        : NetworkState.mode === "wifi" ? NetworkState.wifiGlyph(NetworkState.wifiStrength) + " "
            + (ssid.length > 16 ? ssid.slice(0, 15) + "…" : ssid)
        : NetworkState.wifiEnabled ? "󰤯 Offline" : "󰤮 Off"
    color: popup.visible ? Theme.blue : NetworkState.mode === "none" ? Theme.fgDim : Theme.fg

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: popup.toggle()
    }

    NetworkPopup {
        id: popup
        anchorItem: root
    }
}
