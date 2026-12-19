import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire
import qs.theme
import qs.services

// Dropdown mixer: master output/input on top, per-application streams below.
// Anchored under `anchorItem`; clicking outside the popup dismisses it.
PopupWindow {
    id: root

    required property Item anchorItem

    visible: false
    color: "transparent"
    implicitWidth: 340
    implicitHeight: content.implicitHeight + Theme.padding * 2

    anchor.item: root.anchorItem
    anchor.rect: Qt.rect(0, 0, root.anchorItem.width, root.anchorItem.height + 6)
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom

    // The compositor dismisses a grabbing popup on any outside click,
    // including on the bar widget itself. Remember when that happened so
    // the same click doesn't immediately reopen it.
    property real closedAt: 0

    grabFocus: true
    onVisibleChanged: {
        Audio.watching = root.visible;
        if (root.visible)
            Audio.refresh();
        if (!root.visible) {
            root.closedAt = Date.now();
            outputList.expanded = false;
            inputList.expanded = false;
        }
    }

    function toggle(): void {
        if (root.visible)
            root.visible = false;
        else if (Date.now() - root.closedAt > 250)
            root.visible = true;
    }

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
            spacing: 10

            SectionHeader {
                text: "Output"
            }

            VolumeRow {
                Layout.fillWidth: true
                visible: Audio.sink !== null
                node: Audio.sink
                title: Audio.nodeName(Audio.sink) || "No output"
                titleClickable: true
                expanded: outputList.expanded
                onTitleClicked: outputList.expanded = !outputList.expanded
            }

            DeviceList {
                id: outputList
                Layout.fillWidth: true
                devices: Audio.outputs
                current: Audio.sink
            }

            SectionHeader {
                text: "Input"
            }

            VolumeRow {
                Layout.fillWidth: true
                visible: Audio.source !== null
                node: Audio.source
                title: Audio.nodeName(Audio.source) || "No input"
                glyph: "󰍬"
                mutedGlyph: "󰍭"
                titleClickable: true
                expanded: inputList.expanded
                onTitleClicked: inputList.expanded = !inputList.expanded
            }

            DeviceList {
                id: inputList
                Layout.fillWidth: true
                devices: Audio.inputs
                current: Audio.source
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: Theme.border
            }

            SectionHeader {
                text: "Applications"
            }

            Text {
                visible: Audio.streams.length === 0
                text: "Nothing playing"
                color: Theme.fgDim
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
            }

            Repeater {
                model: Audio.streams

                VolumeRow {
                    required property PwNode modelData

                    readonly property string appName: modelData.properties["application.name"]
                        || modelData.description || modelData.name
                    readonly property string iconName: modelData.properties["application.icon-name"]
                        || modelData.properties["application.process.binary"]
                        || appName.toLowerCase()

                    Layout.fillWidth: true
                    node: modelData
                    title: appName
                    subtitle: modelData.properties["media.name"] ?? ""
                    iconSource: Quickshell.iconPath(iconName, true)
                }
            }
        }
    }

    component SectionHeader: Text {
        color: Theme.fgDim
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize - 2
        font.bold: true
        font.capitalization: Font.AllUppercase
    }
}
