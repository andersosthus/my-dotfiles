import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets

RowLayout {
    spacing: 10

    Repeater {
        model: SystemTray.items

        IconImage {
            id: wrapper
            required property var modelData

            implicitSize: 16
            source: wrapper.modelData.icon

            QsMenuAnchor {
                id: menuAnchor
                menu: wrapper.modelData.menu
                anchor.window: wrapper.QsWindow.window
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton

                onClicked: event => {
                    if (event.button === Qt.LeftButton) {
                        wrapper.modelData.activate();
                    } else if (event.button === Qt.MiddleButton) {
                        wrapper.modelData.secondaryActivate();
                    } else if (wrapper.modelData.hasMenu) {
                        // Anchor the menu just below this icon.
                        const pos = wrapper.mapToItem(null, 0, wrapper.height);
                        menuAnchor.anchor.rect = Qt.rect(pos.x, pos.y, wrapper.width, 1);
                        menuAnchor.open();
                    }
                }
            }
        }
    }
}
