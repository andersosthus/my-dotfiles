import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.theme
import qs.services

// Dropdown with per-core usage (one bar per hardware thread) and per-core
// temperature where the sensor driver exposes it. Anchored under
// `anchorItem`; clicking outside the popup dismisses it.
PopupWindow {
    id: root

    required property Item anchorItem

    // Widest thread count of any core (2 with SMT), so single-thread cores
    // line their bars up with the first thread of SMT cores.
    readonly property int maxThreads: SystemStats.cores.reduce((a, c) => Math.max(a, c.threads.length), 1)
    readonly property bool hasCoreTemps: SystemStats.cores.some(c => !isNaN(c.temp))

    visible: false
    color: "transparent"
    implicitWidth: content.implicitWidth + Theme.padding * 2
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
        if (!root.visible)
            root.closedAt = Date.now();
    }

    function toggle(): void {
        if (root.visible)
            root.visible = false;
        else if (Date.now() - root.closedAt > 250)
            root.visible = true;
    }

    function tempColor(c: real): color {
        return c >= 90 ? Theme.red : c >= 75 ? Theme.orange : c >= 60 ? Theme.yellow : Theme.fg;
    }

    function usageColor(u: real): color {
        return u >= 0.9 ? Theme.red : u >= 0.6 ? Theme.yellow : Theme.blue;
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

            // Summary: total usage + package temperature
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Text {
                    Layout.fillWidth: true
                    text: "CPU"
                    color: Theme.fgDim
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 2
                    font.bold: true
                }

                Text {
                    text: "󰻠 " + Math.round(SystemStats.cpu * 100) + "%"
                    color: root.usageColor(SystemStats.cpu)
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                }

                // Same average as the bar label.
                Text {
                    visible: !isNaN(SystemStats.avgTemp)
                    text: " " + Math.round(SystemStats.avgTemp) + "°C"
                    color: root.tempColor(SystemStats.avgTemp)
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                }

                // Package sensor, only when it differs from the average's
                // source (i.e. per-core sensors exist).
                Text {
                    visible: root.hasCoreTemps && !isNaN(SystemStats.cpuTemp)
                    text: "pkg " + Math.round(SystemStats.cpuTemp) + "°"
                    color: Theme.fgDim
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 2
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: Theme.border
            }

            // One row per physical core: label | one bar per thread | temp.
            // Fixed column widths keep rows aligned; cores with fewer
            // threads (E-cores) leave the trailing slots empty.
            // Modelled on the count (not the array) so the rows aren't torn
            // down and rebuilt every time SystemStats publishes a new sample.
            Repeater {
                model: SystemStats.cores.length

                RowLayout {
                    id: row
                    required property int index
                    readonly property var modelData: SystemStats.cores[index]

                    spacing: 10

                    Text {
                        Layout.preferredWidth: labelMetrics.advanceWidth
                        text: "Core " + row.index
                        color: Theme.fgDim
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize - 1
                    }

                    Repeater {
                        model: root.maxThreads

                        ThreadBar {
                            required property int index
                            usage: row.modelData.threads[index] ?? 0
                            opacity: index < row.modelData.threads.length ? 1 : 0
                        }
                    }

                    Text {
                        visible: root.hasCoreTemps
                        Layout.preferredWidth: tempMetrics.advanceWidth
                        horizontalAlignment: Text.AlignRight
                        text: isNaN(row.modelData.temp) ? "–" : Math.round(row.modelData.temp) + "°"
                        color: isNaN(row.modelData.temp) ? Theme.fgDim : root.tempColor(row.modelData.temp)
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize - 1
                    }
                }
            }
        }
    }

    TextMetrics {
        id: labelMetrics
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize - 1
        text: "Core " + Math.max(10, SystemStats.cores.length - 1)
    }

    TextMetrics {
        id: tempMetrics
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize - 1
        text: "100°"
    }

    // Usage bar + percentage for one hardware thread.
    component ThreadBar: RowLayout {
        id: bar
        property real usage: 0
        spacing: 6

        Rectangle {
            Layout.preferredWidth: 80
            Layout.preferredHeight: 4
            radius: 2
            color: Theme.bgHighlight

            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, bar.usage))
                height: parent.height
                radius: parent.radius
                color: root.usageColor(bar.usage)
            }
        }

        Text {
            id: pct
            Layout.preferredWidth: pctMetrics.advanceWidth
            horizontalAlignment: Text.AlignRight
            text: Math.round(bar.usage * 100) + "%"
            color: Theme.fgDim
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 2

            TextMetrics {
                id: pctMetrics
                font: pct.font
                text: "100%"
            }
        }
    }
}
