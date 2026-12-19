import QtQuick
import qs.theme
import qs.services

// Left click = open mixer popup, right/middle click = mute, scroll = volume.
Item {
    id: root

    // Reserve room for the widest value so the bar doesn't shift when the
    // percentage drops from 3 digits to 2 or 1.
    implicitWidth: Math.max(label.implicitWidth, widest.advanceWidth)
    implicitHeight: label.implicitHeight

    TextMetrics {
        id: widest
        font: label.font
        text: "󰕾 100%"
    }

    Text {
        id: label
        // Nerd Font glyphs — swap for plain text ("vol"/"mute") if you
        // don't run a patched font in the bar.
        text: (Audio.muted ? "󰝟 " : "󰕾 ") + Math.round(Audio.volume * 100) + "%"
        color: popup.visible ? Theme.blue : Audio.muted ? Theme.fgDim : Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: event => {
            if (event.button === Qt.LeftButton)
                popup.toggle();
            else
                Audio.toggleMute();
        }
        onWheel: wheel => Audio.increment(wheel.angleDelta.y > 0 ? 0.05 : -0.05)
    }

    VolumePopup {
        id: popup
        anchorItem: root
    }
}
