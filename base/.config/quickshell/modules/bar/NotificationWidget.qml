import QtQuick
import qs.theme
import qs.services

// Bell with the unread count. Click = notification center,
// right click = toggle do-not-disturb, middle click = clear all.
BarLabel {
    id: root

    readonly property int count: Notifications.history.length

    text: (Notifications.dnd ? "󰂛" : root.count > 0 ? "󰂞" : "󰂚")
        + (root.count > 0 ? " " + root.count : "")
    color: Notifications.centerOpen ? Theme.blue
        : Notifications.dnd ? Theme.yellow
        : root.count > 0 ? Theme.fg : Theme.fgDim

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: event => {
            if (event.button === Qt.RightButton)
                Notifications.setDnd(!Notifications.dnd);
            else if (event.button === Qt.MiddleButton)
                Notifications.closeAll();
            else
                Notifications.centerOpen = !Notifications.centerOpen;
        }
    }
}
