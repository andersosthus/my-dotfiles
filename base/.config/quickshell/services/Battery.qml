pragma Singleton
import Quickshell
import Quickshell.Services.UPower

// Wraps the UPower display device (the compositor-facing "overall" battery).
Singleton {
    id: root

    readonly property UPowerDevice device: UPower.displayDevice
    // UPower always exposes a display device, even on desktops — only treat it
    // as a battery once it's ready and reports a present laptop battery.
    readonly property bool available: (device?.ready ?? false)
        && device.isLaptopBattery
        && device.isPresent

    // UPowerDevice.percentage is 0.0–1.0 in Quickshell.
    readonly property int percent: Math.round((device?.percentage ?? 0) * 100)

    readonly property bool charging: device?.state === UPowerDeviceState.Charging
    readonly property bool onBattery: UPower.onBattery
    readonly property bool low: root.onBattery && root.percent <= 20
}
