import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import Quickshell.Widgets
import qs.theme
import qs.services

// One volume control for a PwNode: icon, label, slider, percentage and a
// mute button. The leading icon is a Nerd Font glyph (`glyph`) unless an
// app icon (`iconSource`) is given; the mute button always uses the glyphs.
RowLayout {
    id: root

    required property PwNode node
    property string title: ""
    property string subtitle: ""
    property string glyph: "󰕾"
    property string mutedGlyph: "󰝟"
    property string iconSource: ""
    // When set, the title is clickable (with a chevron) and emits
    // titleClicked; `expanded` flips the chevron.
    property bool titleClickable: false
    property bool expanded: false

    signal titleClicked()

    readonly property bool muted: node?.audio?.muted ?? false
    readonly property real volume: node?.audio?.volume ?? 0

    spacing: 10

    // Scroll anywhere over the row to nudge this node's volume. Scaled by
    // the delta so touchpads (many small events) and wheels (120 per notch,
    // 5% each) both feel right.
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => Audio.setNodeVolume(root.node, root.volume + event.angleDelta.y / 120 * 0.05)
    }

    // Device glyph or app icon
    Item {
        Layout.preferredWidth: 24
        Layout.preferredHeight: 24

        Text {
            anchors.centerIn: parent
            visible: root.iconSource === ""
            text: root.glyph
            color: root.muted ? Theme.fgDim : Theme.blue
            font.family: Theme.fontFamily
            font.pixelSize: 18
        }

        IconImage {
            anchors.centerIn: parent
            visible: root.iconSource !== ""
            implicitSize: 20
            source: root.iconSource
            opacity: root.muted ? 0.4 : 1
        }
    }

    ColumnLayout {
        id: labels
        Layout.fillWidth: true
        spacing: 4

        // Full title/subtitle on hover, but only when the row elides them.
        HoverHandler {
            id: labelHover
        }

        ToolTip {
            parent: root
            visible: labelHover.hovered && !sliderArea.pressed
                && (titleText.truncated || subtitleText.truncated)
            delay: 400
            x: 0
            y: labels.y + titleText.height + 4
            width: Math.min(implicitWidth, root.width)
            padding: 8

            contentItem: Text {
                text: root.subtitle !== "" && root.subtitle !== root.title
                    ? root.title + "\n" + root.subtitle : root.title
                wrapMode: Text.Wrap
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 1
            }

            background: Rectangle {
                radius: Theme.rounding
                color: Theme.bgAlt
                border.color: Theme.border
                border.width: 1
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                id: titleText
                Layout.fillWidth: true
                text: root.title
                elide: Text.ElideRight
                color: titleArea.containsMouse ? Theme.blue : root.muted ? Theme.fgDim : Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize

                MouseArea {
                    id: titleArea
                    anchors.fill: parent
                    enabled: root.titleClickable
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.titleClicked()
                }
            }

            Text {
                visible: root.titleClickable
                text: root.expanded ? "󰅃" : "󰅀"
                color: Theme.fgDim
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
            }

            Text {
                text: Math.round(root.volume * 100) + "%"
                color: Theme.fgDim
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 1
            }
        }

        Text {
            id: subtitleText
            Layout.fillWidth: true
            visible: root.subtitle !== "" && root.subtitle !== root.title
            text: root.subtitle
            elide: Text.ElideRight
            color: Theme.fgDim
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 2
        }

        // Slider: click/drag to set.
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 14

            Rectangle {
                id: track
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 4
                radius: 2
                color: Theme.bgHighlight

                Rectangle {
                    width: track.width * Math.min(1, root.volume)
                    height: parent.height
                    radius: parent.radius
                    color: root.muted ? Theme.fgDim : Theme.blue
                }
            }

            Rectangle {
                x: track.width * Math.min(1, root.volume) - width / 2
                anchors.verticalCenter: parent.verticalCenter
                width: 12
                height: 12
                radius: 6
                color: root.muted ? Theme.fgDim : Theme.fg
                visible: sliderArea.containsMouse || sliderArea.pressed
            }

            MouseArea {
                id: sliderArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor

                function apply(x: real): void {
                    Audio.setNodeVolume(root.node, x / width);
                }

                onPressed: mouse => apply(mouse.x)
                onPositionChanged: mouse => {
                    if (pressed)
                        apply(mouse.x);
                }
            }
        }
    }

    // Mute toggle
    Rectangle {
        Layout.preferredWidth: 30
        Layout.preferredHeight: 30
        radius: Theme.rounding
        color: root.muted ? Theme.red : muteArea.containsMouse ? Theme.bgHighlight : Theme.bgAlt
        border.color: Theme.border
        border.width: root.muted ? 0 : 1

        Text {
            anchors.centerIn: parent
            text: root.muted ? root.mutedGlyph : root.glyph
            color: root.muted ? Theme.bg : Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 16
        }

        MouseArea {
            id: muteArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Audio.toggleNodeMute(root.node)
        }
    }
}
