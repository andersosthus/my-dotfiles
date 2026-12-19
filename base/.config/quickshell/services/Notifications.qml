pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import QtQuick

// org.freedesktop.Notifications server. Only one daemon can own the bus
// name, so swaync/mako/dunst must not be running alongside this.
//
// Every notification is tracked (kept in history) until dismissed.
// `popups` is the subset currently shown as toasts; a toast timing out
// only hides it, the notification stays in the center.
//
// IPC (mirrors the old swaync-client binds):
//   qs ipc call notifications closeLatest
//   qs ipc call notifications closeAll
//   qs ipc call notifications toggleCenter
//   qs ipc call notifications toggleDnd
Singleton {
    id: root

    // Newest first. Plain JS arrays (not list<Notification>): ScriptModel
    // can't take a QML list reference as its values.
    readonly property var history: [...server.trackedNotifications.values].reverse()
    property var popups: []

    readonly property bool dnd: persist.dnd
    property bool centerOpen: false

    // Fallback toast lifetime when the sender doesn't specify one.
    readonly property int defaultTimeout: 5000
    // Oldest toasts beyond this are dropped (they stay in the center).
    readonly property int maxPopups: 5

    // Arrival time per notification id (ids are reused on replace, which
    // is what we want: a replaced notification counts as new).
    property var receivedAt: ({})

    function dismissPopup(n: Notification): void {
        root.popups = root.popups.filter(p => p !== n);
    }

    function closeLatest(): void {
        const n = root.popups[0] ?? root.history[0];
        n?.dismiss();
    }

    function closeAll(): void {
        // Copy first: dismissing mutates trackedNotifications.
        for (const n of [...root.history])
            n.dismiss();
        root.centerOpen = false;
    }

    function setDnd(on: bool): void {
        persist.dnd = on;
        // Muting also clears what's already on screen.
        if (on)
            root.popups = root.popups.filter(n => n.urgency === NotificationUrgency.Critical);
    }

    // Toast lifetime in ms, or 0 for "stay until dismissed".
    // expireTimeout is the raw spec value in ms; <0 means "server default".
    function timeoutFor(n: Notification): int {
        if (n.urgency === NotificationUrgency.Critical || n.resident)
            return 0;
        if (n.expireTimeout < 0)
            return root.defaultTimeout;
        return Math.round(n.expireTimeout);
    }

    // Image hint (usually a sender avatar/thumbnail) wins over the app icon.
    function iconSource(n: Notification): string {
        if (n.image)
            return n.image;
        const icon = n.appIcon || n.desktopEntry;
        if (!icon)
            return "";
        if (icon.startsWith("/"))
            return "file://" + icon;
        if (icon.includes("://"))
            return icon;
        return Quickshell.iconPath(icon, true);
    }

    PersistentProperties {
        id: persist
        reloadableId: "notifications"

        property bool dnd: false
    }

    NotificationServer {
        id: server

        keepOnReload: true
        persistenceSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        bodyImagesSupported: false
        actionsSupported: true
        actionIconsSupported: false
        imageSupported: true
        inlineReplySupported: false

        onNotification: n => {
            n.tracked = true;

            const times = Object.assign({}, root.receivedAt);
            times[n.id] = Date.now();
            root.receivedAt = times;

            n.closed.connect(() => root.dismissPopup(n));

            if (root.dnd && n.urgency !== NotificationUrgency.Critical)
                return;
            // A replacement reuses the object; move it back to the top.
            root.popups = [n, ...root.popups.filter(p => p !== n)].slice(0, root.maxPopups);
        }
    }

    IpcHandler {
        target: "notifications"

        function closeLatest(): void {
            root.closeLatest();
        }

        function closeAll(): void {
            root.closeAll();
        }

        function toggleCenter(): void {
            root.centerOpen = !root.centerOpen;
        }

        // Returns the new state so binds can show feedback.
        function toggleDnd(): bool {
            root.setDnd(!root.dnd);
            return root.dnd;
        }

        function getDnd(): bool {
            return root.dnd;
        }
    }
}
