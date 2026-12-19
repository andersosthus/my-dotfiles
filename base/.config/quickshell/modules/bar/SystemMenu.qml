import QtQuick
import qs.theme

// Bar button (far left) that opens the power/session popup.
Item {
    id: root

    implicitWidth: label.implicitWidth
    implicitHeight: label.implicitHeight

    Text {
        id: label
        // Nerd Font glyph: fa-power_off.
        text: ""
        color: popup.visible || area.containsMouse ? Theme.blue : Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize + 2
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: popup.toggle()
    }

    SystemPopup {
        id: popup
        anchorItem: root
    }
}
