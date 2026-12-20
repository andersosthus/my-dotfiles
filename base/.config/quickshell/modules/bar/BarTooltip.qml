import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.theme

// Hover tooltip anchored under `anchorItem`: a `title` line with an
// optional dimmer `subtitle`. Unlike the click popups it never grabs
// focus; the caller drives `visible`, usually from a HoverHandler.
PopupWindow {
    id: root

    required property Item anchorItem
    property string title: ""
    property string subtitle: ""

    visible: false
    color: "transparent"
    implicitWidth: content.implicitWidth + Theme.padding * 2
    implicitHeight: content.implicitHeight + Theme.padding * 2

    anchor.item: root.anchorItem
    anchor.rect: Qt.rect(0, 0, root.anchorItem.width, root.anchorItem.height + 6)
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom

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
            spacing: 2

            Text {
                text: root.title
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
            }

            Text {
                visible: root.subtitle !== ""
                text: root.subtitle
                color: Theme.fgDim
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 2
            }
        }
    }
}
