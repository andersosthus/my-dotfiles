import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications
import QtQuick
import QtQuick.Layouts
import qs.theme
import qs.services

// One notification: icon, app + time, summary, body, action buttons.
// Click = default action (or just dismiss), close button = dismiss.
// Shared by the toast stack and the notification center.
Rectangle {
    id: root

    required property Notification notification
    // HoverHandler stays true over the buttons too (the toast timer pauses on it).
    readonly property bool hovered: hoverHandler.hovered
    readonly property bool critical: notification.urgency === NotificationUrgency.Critical

    // "default" is the click-the-body action; the rest become buttons.
    readonly property var defaultAction: Array.from(notification.actions).find(a => a.identifier === "default") ?? null
    readonly property var buttons: Array.from(notification.actions).filter(a => a.identifier !== "default")

    readonly property string icon: Notifications.iconSource(notification)
    readonly property real received: Notifications.receivedAt[notification.id] ?? Date.now()

    implicitHeight: content.implicitHeight + Theme.padding * 2
    radius: Theme.rounding
    color: root.hovered ? Theme.bgAlt : Theme.bg
    border.color: root.critical ? Theme.red : Theme.border
    border.width: 1

    function activate(): void {
        if (root.defaultAction)
            root.defaultAction.invoke();
        else
            root.notification.dismiss();
    }

    HoverHandler {
        id: hoverHandler
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton)
                root.notification.dismiss();
            else
                root.activate();
        }
    }

    RowLayout {
        id: content
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: Theme.padding
        }
        spacing: 12

        IconImage {
            Layout.alignment: Qt.AlignTop
            visible: root.icon !== ""
            implicitSize: 40
            source: root.icon
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Label {
                    Layout.fillWidth: true
                    text: root.notification.appName || "Notification"
                    color: root.critical ? Theme.red : Theme.fgDim
                    font.pixelSize: Theme.fontSize - 2
                    elide: Text.ElideRight
                }

                Label {
                    text: Qt.formatTime(new Date(root.received), "HH:mm")
                    color: Theme.fgDim
                    font.pixelSize: Theme.fontSize - 2
                }

                Label {
                    text: "󰅖" // nf-md-close
                    color: closeArea.containsMouse ? Theme.red : Theme.fgDim

                    MouseArea {
                        id: closeArea
                        anchors.fill: parent
                        anchors.margins: -4
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.notification.dismiss()
                    }
                }
            }

            Label {
                Layout.fillWidth: true
                visible: text !== ""
                text: root.notification.summary
                font.bold: true
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }

            Label {
                Layout.fillWidth: true
                visible: text !== ""
                text: root.notification.body
                textFormat: Text.StyledText
                color: Theme.fg
                font.pixelSize: Theme.fontSize - 1
                wrapMode: Text.Wrap
                maximumLineCount: 5
                elide: Text.ElideRight
                linkColor: Theme.blue
                onLinkActivated: link => Qt.openUrlExternally(link)
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 4
                visible: root.buttons.length > 0
                spacing: 6

                Repeater {
                    model: root.buttons

                    Rectangle {
                        id: button
                        required property NotificationAction modelData

                        Layout.fillWidth: true
                        implicitHeight: 28
                        radius: Theme.rounding - 2
                        color: buttonArea.containsMouse ? Theme.bgHighlight : Theme.bgAlt

                        Label {
                            anchors.centerIn: parent
                            width: Math.min(implicitWidth, parent.width - 12)
                            text: button.modelData.text
                            color: buttonArea.containsMouse ? Theme.blue : Theme.fg
                            font.pixelSize: Theme.fontSize - 1
                            elide: Text.ElideRight
                        }

                        MouseArea {
                            id: buttonArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: button.modelData.invoke()
                        }
                    }
                }
            }
        }
    }

    component Label: Text {
        color: Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
    }
}
