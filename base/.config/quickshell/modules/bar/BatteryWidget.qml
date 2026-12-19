import QtQuick
import Quickshell
import Quickshell.Io
import qs.theme
import qs.services

// Click = `tlp fullcharge` (charge to 100% once; thresholds come back on the
// next tlp start/reboot). Needs root, so it goes through pkexec and the polkit agent prompts.
BarLabel {
    visible: Battery.available

    text: (Battery.charging ? "󰂄 " : "󰁹 ") + Battery.percent + "%"
    placeholder: "󰁹 100%"
    color: fullCharge.running ? Theme.blue : Battery.low ? Theme.red : Battery.charging ? Theme.green : Theme.fg

    Process {
        id: fullCharge
        command: ["pkexec", "tlp", "fullcharge"]
        stderr: StdioCollector {
            id: fullChargeErr
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0)
                Quickshell.execDetached(["notify-send", "-u", "critical", "tlp fullcharge failed",
                    fullChargeErr.text.trim() || "exit code " + exitCode]);
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: if (!fullCharge.running) fullCharge.running = true
    }
}
