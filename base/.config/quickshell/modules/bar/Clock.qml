import QtQuick
import Quickshell
import qs.theme

// Click = toggle month calendar popup.
Text {
    id: root

    color: popup.visible ? Theme.blue : Theme.fg
    font.family: Theme.fontFamily
    font.pixelSize: Theme.fontSize
    text: Qt.formatDateTime(clock.date, "ddd d MMM   HH:mm")

    // Only ticks once a minute — bump precision to SystemClock.Seconds
    // if you add seconds to the format string.
    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: popup.toggle()
    }

    CalendarPopup {
        id: popup
        anchorItem: root
        today: clock.date
    }
}
