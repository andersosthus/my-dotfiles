pragma Singleton
import Quickshell
import Quickshell.Bluetooth
import QtQuick

// Wraps Quickshell.Bluetooth (BlueZ) for the bar. `available` is false when
// there's no adapter, so the widget can hide itself. `devices` is connected
// first, then paired, then by name; unnamed scan results are left out.
Singleton {
    id: root

    readonly property BluetoothAdapter adapter: Bluetooth.defaultAdapter
    readonly property bool available: root.adapter !== null
    readonly property bool enabled: root.adapter?.enabled ?? false

    readonly property var devices: (root.adapter?.devices.values ?? [])
        .filter(d => d.paired || d.connected || (d.deviceName !== "" && d.name !== d.address))
        .sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired) || a.name.localeCompare(b.name))
    readonly property var connected: root.devices.filter(d => d.connected)

    function setEnabled(enabled: bool): void {
        if (root.adapter)
            root.adapter.enabled = enabled;
    }

    // Nerd Font glyph from the BlueZ icon name (freedesktop-style).
    function glyph(icon: string): string {
        if (icon.startsWith("audio-headset") || icon.startsWith("audio-headphones"))
            return "󰋋";
        if (icon.startsWith("audio"))
            return "󰓃";
        if (icon === "input-mouse")
            return "󰍽";
        if (icon === "input-keyboard")
            return "󰌌";
        if (icon === "input-gaming")
            return "󰊴";
        if (icon === "phone")
            return "󰏲";
        if (icon === "computer")
            return "󰟀";
        return "󰂯";
    }
}
