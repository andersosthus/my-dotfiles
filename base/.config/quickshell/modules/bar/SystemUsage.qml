import QtQuick
import QtQuick.Layouts
import qs.theme
import qs.services

RowLayout {
    spacing: 16

    // Nerd Font glyphs: md-cpu_64_bit, md-memory.
    // Click the CPU label for the per-core popup.
    BarLabel {
        id: cpuLabel
        text: "󰻠 " + Math.round(SystemStats.cpu * 100) + "%"
            + (isNaN(SystemStats.avgTemp) ? "" : " " + Math.round(SystemStats.avgTemp) + "°")
        placeholder: isNaN(SystemStats.avgTemp) ? "󰻠 100%" : "󰻠 100% 100°"
        color: cpuPopup.visible ? Theme.blue : SystemStats.cpu >= 0.9 ? Theme.red : Theme.fg

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: cpuPopup.toggle()
        }

        CpuPopup {
            id: cpuPopup
            anchorItem: cpuLabel
        }
    }

    BarLabel {
        text: "󰍛 " + Math.round(SystemStats.mem * 100) + "%"
        placeholder: "󰍛 100%"
        color: SystemStats.mem >= 0.9 ? Theme.red : Theme.fg
    }
}
