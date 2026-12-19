pragma Singleton
import Quickshell
import Quickshell.Networking
import QtQuick

// Wraps Quickshell.Networking (NetworkManager backend) for the bar.
// `mode` is "wired", "wifi" or "none" — a connected cable wins over wifi.
// `networks` is the wifi scan list: in-range (or active) networks only,
// connected first, then by signal strength.
Singleton {
    id: root

    readonly property var devices: Networking.devices.values

    // Prefer a connected device of each type, else the first one found.
    readonly property var wired: root.pick(DeviceType.Wired)
    readonly property var wifi: root.pick(DeviceType.Wifi)

    readonly property bool wiredUp: root.wired?.connected ?? false
    readonly property var wifiNetwork: root.wifi?.networks.values.find(n => n.connected) ?? null
    readonly property string mode: root.wiredUp ? "wired" : root.wifiNetwork ? "wifi" : "none"

    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property real wifiStrength: root.wifiNetwork?.signalStrength ?? 0

    readonly property var networks: (root.wifi?.networks.values ?? [])
        .filter(n => n.signalStrength > 0 || n.connected || n.stateChanging)
        .sort((a, b) => (b.connected - a.connected) || (b.signalStrength - a.signalStrength))

    function pick(type: int): var {
        const matching = root.devices.filter(d => d.type === type);
        return matching.find(d => d.connected) ?? matching[0] ?? null;
    }

    function setWifiEnabled(enabled: bool): void {
        Networking.wifiEnabled = enabled;
    }

    // Nerd Font md-wifi_strength_1..4 (outline glyph for ~no signal).
    function wifiGlyph(strength: real): string {
        return strength > 0.75 ? "󰤨" : strength > 0.5 ? "󰤥" : strength > 0.25 ? "󰤢" : strength > 0.05 ? "󰤟" : "󰤯";
    }
}
