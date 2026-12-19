import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.theme

// Dropdown month calendar (Monday-first, ISO week numbers). Opens on the
// current month; arrows or scroll change month, clicking the title jumps
// back to today. Anchored under `anchorItem`; outside click dismisses it.
PopupWindow {
    id: root

    required property Item anchorItem
    // Passed in from the bar clock so "today" stays in sync with it.
    property date today: new Date()

    // First day of the month being shown.
    property int viewYear: today.getFullYear()
    property int viewMonth: today.getMonth()

    visible: false
    color: "transparent"
    implicitWidth: content.implicitWidth + Theme.padding * 2
    implicitHeight: content.implicitHeight + Theme.padding * 2

    anchor.item: root.anchorItem
    anchor.rect: Qt.rect(0, 0, root.anchorItem.width, root.anchorItem.height + 6)
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom

    // See VolumePopup: the compositor closes a grabbing popup on any outside
    // click, including the clock itself, so ignore the same click reopening it.
    property real closedAt: 0

    grabFocus: true
    onVisibleChanged: {
        if (root.visible)
            root.goToToday();
        else
            root.closedAt = Date.now();
    }

    function toggle(): void {
        if (root.visible)
            root.visible = false;
        else if (Date.now() - root.closedAt > 250)
            root.visible = true;
    }

    function goToToday(): void {
        root.viewYear = root.today.getFullYear();
        root.viewMonth = root.today.getMonth();
    }

    function shiftMonth(delta: int): void {
        const d = new Date(root.viewYear, root.viewMonth + delta, 1);
        root.viewYear = d.getFullYear();
        root.viewMonth = d.getMonth();
    }

    function isoWeek(d: date): int {
        // Thursday of this week decides which year the week belongs to.
        const t = new Date(d.getFullYear(), d.getMonth(), d.getDate());
        t.setDate(t.getDate() + 3 - (t.getDay() + 6) % 7);
        const jan4 = new Date(t.getFullYear(), 0, 4);
        return 1 + Math.round(((t - jan4) / 86400000 - 3 + (jan4.getDay() + 6) % 7) / 7);
    }

    // Monday on or before the 1st; the grid always shows 6 weeks.
    readonly property date gridStart: {
        const first = new Date(root.viewYear, root.viewMonth, 1);
        return new Date(root.viewYear, root.viewMonth, 1 - (first.getDay() + 6) % 7);
    }

    readonly property int cellSize: 32

    Rectangle {
        anchors.fill: parent
        radius: Theme.rounding
        color: Theme.bg
        border.color: Theme.border
        border.width: 1

        ColumnLayout {
            id: content
            anchors.centerIn: parent
            spacing: 8

            // Header: ‹  October 2026  ›
            RowLayout {
                Layout.fillWidth: true

                NavButton {
                    text: "󰅁"
                    onClicked: root.shiftMonth(-1)
                }

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: Qt.formatDate(new Date(root.viewYear, root.viewMonth, 1), "MMMM yyyy")
                    color: titleArea.containsMouse ? Theme.blue : Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize + 1
                    font.bold: true

                    MouseArea {
                        id: titleArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.goToToday()
                    }
                }

                NavButton {
                    text: "󰅂"
                    onClicked: root.shiftMonth(1)
                }
            }

            GridLayout {
                columns: 8
                rowSpacing: 0
                columnSpacing: 0

                // Weekday header row, with an empty corner above week numbers.
                Item {
                    implicitWidth: root.cellSize
                    implicitHeight: root.cellSize
                }

                Repeater {
                    model: 7

                    Cell {
                        required property int index
                        // dayName() is Sunday-based; shift to Monday-first.
                        text: Qt.locale().dayName((index + 1) % 7, Locale.ShortFormat).slice(0, 2)
                        color: index >= 5 ? Theme.magenta : Theme.fgDim
                        font.bold: true
                    }
                }

                // 6 weeks × (week number + 7 days), flattened for GridLayout.
                Repeater {
                    model: 6 * 8

                    Cell {
                        id: cell

                        required property int index
                        readonly property int column: index % 8
                        readonly property bool isWeekNumber: column === 0
                        // For the week-number column this is that row's Monday.
                        readonly property date day: new Date(root.gridStart.getFullYear(),
                            root.gridStart.getMonth(),
                            root.gridStart.getDate() + Math.floor(index / 8) * 7 + Math.max(column - 1, 0))
                        readonly property bool inMonth: day.getMonth() === root.viewMonth
                        readonly property bool isToday: !isWeekNumber
                            && day.toDateString() === root.today.toDateString()

                        text: isWeekNumber ? root.isoWeek(day) : day.getDate()
                        font.pixelSize: isWeekNumber ? Theme.fontSize - 2 : Theme.fontSize
                        font.bold: isToday
                        color: isToday ? Theme.bg
                            : isWeekNumber ? Theme.fgDim
                            : !inMonth ? Theme.border
                            : column >= 6 ? Theme.magenta
                            : Theme.fg

                        Rectangle {
                            z: -1
                            anchors.centerIn: parent
                            width: root.cellSize - 4
                            height: root.cellSize - 4
                            radius: width / 2
                            visible: cell.isToday
                            color: Theme.blue
                        }
                    }
                }
            }
        }

        // Scroll anywhere in the popup to flip months.
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => root.shiftMonth(event.angleDelta.y > 0 ? -1 : 1)
        }
    }

    component Cell: Text {
        Layout.preferredWidth: root.cellSize
        Layout.preferredHeight: root.cellSize
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
    }

    component NavButton: Text {
        id: btn

        signal clicked

        color: navArea.containsMouse ? Theme.blue : Theme.fgDim
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize + 2
        leftPadding: 6
        rightPadding: 6

        MouseArea {
            id: navArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }
    }
}
