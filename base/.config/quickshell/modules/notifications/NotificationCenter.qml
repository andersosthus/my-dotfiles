import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.theme
import qs.services

// Notification history panel, top-right of the focused monitor.
// Opened from the bar bell or:  qs ipc call notifications toggleCenter
// Covers the monitor (transparently) so an outside click or Esc closes it.
PanelWindow {
    id: root

    visible: Notifications.centerOpen

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Normal
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell:notification-center"
    WlrLayershell.keyboardFocus: root.visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    color: "transparent"

    // Follow the focused monitor at the moment it opens.
    onVisibleChanged: {
        if (!root.visible)
            return;
        const mon = Hyprland.focusedMonitor?.name;
        root.screen = Quickshell.screens.find(s => s.name === mon) ?? root.screen;
        panel.forceActiveFocus();
    }

    MouseArea {
        anchors.fill: parent
        onClicked: Notifications.centerOpen = false
    }

    Rectangle {
        id: panel
        anchors {
            top: parent.top
            right: parent.right
            margins: 8
        }
        width: 400
        height: Math.min(parent.height - 16, content.implicitHeight + Theme.padding * 2)
        radius: Theme.rounding
        color: Theme.bg
        border.color: Theme.border
        border.width: 1
        focus: true

        Keys.onEscapePressed: Notifications.centerOpen = false

        // Swallow clicks so they don't reach the backdrop.
        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            id: content
            anchors.fill: parent
            anchors.margins: Theme.padding
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Label {
                    Layout.fillWidth: true
                    text: "Notifications"
                    color: Theme.fgDim
                    font.pixelSize: Theme.fontSize - 2
                    font.bold: true
                    font.capitalization: Font.AllUppercase
                }

                HeaderButton {
                    text: Notifications.dnd ? "󰂛 Silenced" : "󰂚 Silence"
                    active: Notifications.dnd
                    onClicked: Notifications.setDnd(!Notifications.dnd)
                }

                HeaderButton {
                    visible: Notifications.history.length > 0
                    text: "󰎟 Clear"
                    onClicked: Notifications.closeAll()
                }
            }

            Label {
                visible: Notifications.history.length === 0
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 12
                Layout.bottomMargin: 12
                text: "No notifications"
                color: Theme.fgDim
            }

            ListView {
                id: list
                Layout.fillWidth: true
                Layout.fillHeight: true
                implicitHeight: contentHeight
                visible: count > 0
                clip: true
                spacing: 8
                boundsBehavior: Flickable.StopAtBounds

                model: ScriptModel {
                    values: Notifications.history
                }

                delegate: NotificationCard {
                    required property var modelData
                    notification: modelData
                    width: list.width
                    color: hovered ? Theme.bgHighlight : Theme.bgAlt
                }

                remove: Transition {
                    NumberAnimation { property: "opacity"; to: 0; duration: 120 }
                }
                displaced: Transition {
                    NumberAnimation { property: "y"; duration: 150; easing.type: Easing.OutCubic }
                }
            }
        }
    }

    component HeaderButton: Label {
        id: btn
        property bool active: false
        signal clicked

        color: btnArea.containsMouse ? Theme.blue : btn.active ? Theme.yellow : Theme.fgDim
        font.pixelSize: Theme.fontSize - 1

        MouseArea {
            id: btnArea
            anchors.fill: parent
            anchors.margins: -4
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }
    }

    component Label: Text {
        color: Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
    }
}
