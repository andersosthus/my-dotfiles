import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.theme

PanelWindow {
    id: root

    // Set by Variants in shell.qml — one Bar per screen.
    required property ShellScreen modelData
    screen: modelData

    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: Theme.barHeight
    color: Theme.bg

    // Anchoring to three edges gives an automatic exclusion zone,
    // so Hyprland tiles windows below the bar.

    // Left: system (power) menu, workspaces
    RowLayout {
        anchors {
            left: parent.left
            leftMargin: Theme.padding
            verticalCenter: parent.verticalCenter
        }
        spacing: 16

        SystemMenu {}
        Workspaces {
            screen: root.modelData
        }
    }

    // Center: clock (anchored center so the sides can't push it around)
    Clock {
        anchors.centerIn: parent
    }

    // Right: cpu/mem, network, bluetooth, volume, battery, tray, notifications
    RowLayout {
        anchors {
            right: parent.right
            rightMargin: Theme.padding
            verticalCenter: parent.verticalCenter
        }
        spacing: 16

        SystemUsage {}
        NetworkWidget {}
        BluetoothWidget {}
        Volume {}
        BatteryWidget {}
        SysTray {}
        NotificationWidget {}
    }
}
