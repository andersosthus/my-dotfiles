import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import qs.theme
import qs.services

// Toast stack, top-right of the focused monitor, newest on top.
// Each toast hides after its timeout (paused while hovered); hiding only
// removes the toast, the notification stays in the center until dismissed.
PanelWindow {
    id: root

    readonly property int gap: 8

    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? null
    visible: Notifications.popups.length > 0 && !Notifications.centerOpen

    anchors {
        top: true
        right: true
    }
    margins {
        top: root.gap
        right: root.gap
    }
    exclusionMode: ExclusionMode.Normal
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell:notifications"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"

    implicitWidth: 380
    implicitHeight: Math.max(1, list.contentHeight)

    ListView {
        id: list
        anchors.fill: parent
        spacing: root.gap
        interactive: false

        model: ScriptModel {
            values: Notifications.popups
        }

        delegate: NotificationCard {
            id: card

            required property var modelData
            notification: modelData
            width: list.width

            readonly property int timeout: Notifications.timeoutFor(modelData)

            Timer {
                running: card.timeout > 0 && !card.hovered
                interval: card.timeout
                onTriggered: Notifications.dismissPopup(card.notification)
            }
        }

        add: Transition {
            NumberAnimation { property: "x"; from: 380; duration: 180; easing.type: Easing.OutCubic }
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 180 }
        }
        displaced: Transition {
            NumberAnimation { property: "y"; duration: 150; easing.type: Easing.OutCubic }
        }
    }
}
