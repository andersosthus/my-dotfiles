//@ pragma UseQApplication
import Quickshell
import qs.modules.bar
import qs.modules.launcher
import qs.modules.notifications

ShellRoot {
    // One bar per connected monitor. Variants instantiates the delegate
    // once per entry in the model and assigns it to `modelData`.
    Variants {
        model: Quickshell.screens

        Bar {}
    }

    // Single launcher instance, toggled over IPC:
    //   qs ipc call launcher toggle
    Launcher {}

    // Notification toasts + history panel (server lives in services/).
    //   qs ipc call notifications toggleCenter
    NotificationPopups {}
    NotificationCenter {}
}
