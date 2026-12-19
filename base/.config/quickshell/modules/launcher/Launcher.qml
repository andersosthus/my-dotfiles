import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import qs.theme

// App launcher on the overlay layer of the focused monitor.
// Toggle from Hyprland with:  qs ipc call launcher toggle
//
// Ranking: fuzzy match over name / generic name / keywords / comment,
// boosted by frecency (launch count weighted by how recently it was used).
// Usage is persisted to Quickshell.statePath("launcher.json").
//
// Input starting with ":" switches to command mode, which lists the
// built-in `commands` below instead of apps.
PanelWindow {
    id: root

    visible: false

    // Terminal used for desktop entries with Terminal=true.
    readonly property list<string> terminal: ["ghostty", "-e"]

    // Commands reachable as ":<name>". Glyphs are Nerd Font (md-power,
    // md-restart, md-lock); keywords are matched like app keywords.
    readonly property var commands: [
        { name: "shutdown", description: "Power off the machine", glyph: "\u{F0425}", accent: Theme.red,
          keywords: ["poweroff", "halt"], command: ["systemctl", "poweroff"] },
        { name: "reboot", description: "Restart the machine", glyph: "\u{F0709}", accent: Theme.orange,
          keywords: ["restart"], command: ["systemctl", "reboot"] },
        { name: "lock", description: "Lock the screen", glyph: "\u{F033E}", accent: Theme.blue,
          keywords: ["screen", "hyprlock"], command: ["sh", "-c", "pidof hyprlock || hyprlock"] }
    ]

    // Cover the whole monitor so clicks outside the card can dismiss it.
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell:launcher"
    WlrLayershell.keyboardFocus: root.visible
        ? WlrKeyboardFocus.Exclusive
        : WlrKeyboardFocus.None
    color: "transparent"

    readonly property string query: searchField.text.trim().toLowerCase()

    // When set, the list shows this app's desktop actions instead of apps.
    property var actionsFor: null
    // Search text to restore when leaving the actions view.
    property string savedQuery: ""

    readonly property bool commandMode: !root.actionsFor && root.query.startsWith(":")

    // Every row is { item, app }: `item` is what runs (DesktopEntry,
    // DesktopAction or command), `app` the entry it belongs to (the entry
    // itself for app rows, null for commands).
    readonly property var rows: root.actionsFor
        ? Array.from(root.actionsFor.actions)
            .filter(a => a.name.toLowerCase().includes(root.query))
            .map(a => ({ item: a, app: root.actionsFor }))
        : root.commandMode ? root.matchingCommands
        : root.apps

    // Ranked like apps: match score boosted by frecency (tracked under
    // ":<name>"), so a bare ":" lists the most used commands first. Ties
    // keep registry order.
    readonly property var matchingCommands: {
        const q = root.query.slice(1).trim();
        const usage = usageStore.usage;
        return root.commands
            .map((c, i) => {
                const boost = Math.min(root.frecency(`:${c.name}`, usage) * 5, 150);
                const m = q === "" ? 1 : Math.max(
                    root.matchText(q, c.name),
                    ...c.keywords.map(k => root.matchText(q, k) * 0.5));
                return { cmd: c, index: i, score: m > 0 ? m + boost : 0 };
            })
            .filter(r => r.score > 0)
            .sort((a, b) => b.score - a.score || a.index - b.index)
            .map(r => ({ item: r.cmd, app: null }));
    }

    readonly property var apps: {
        if (root.commandMode)
            return [];
        const q = root.query;
        const usage = usageStore.usage;
        const entries = DesktopEntries.applications.values.filter(a => !a.noDisplay);
        return entries
            .map(a => ({ item: a, app: a, score: root.score(a, q, usage) }))
            .filter(r => r.score > 0)
            .concat(root.actionMatches(entries, q, usage))
            .sort((a, b) => b.score - a.score
                || a.item.name.localeCompare(b.item.name))
            .map(r => ({ item: r.item, app: r.app }));
    }

    // ---- scoring -------------------------------------------------------

    // How well `q` matches `text`: exact > prefix > word prefix > substring
    // > in-order subsequence (with a bonus for consecutive characters).
    function matchText(q: string, text: string): real {
        if (!text)
            return 0;
        const t = text.toLowerCase();
        if (t === q)
            return 1000;
        if (t.startsWith(q))
            return 800;
        if (t.split(/[\s\-_.]+/).some(w => w.startsWith(q)))
            return 600;
        if (t.includes(q))
            return 400;

        let ti = 0, run = 0, bonus = 0;
        for (let qi = 0; qi < q.length; qi++) {
            const found = t.indexOf(q[qi], ti);
            if (found < 0)
                return 0;
            run = found === ti ? run + 1 : 0;
            bonus += run * 10;
            ti = found + 1;
        }
        return 100 + Math.min(bonus, 150) - Math.min(t.length, 50);
    }

    function frecency(id: string, usage: var): real {
        const u = usage[id];
        if (!u)
            return 0;
        const days = (Date.now() - u.last) / 86400000;
        const weight = days < 1 ? 4 : days < 7 ? 2 : days < 30 ? 1 : 0.5;
        return u.count * weight;
    }

    function score(app: var, q: string, usage: var): real {
        const boost = Math.min(root.frecency(app.id, usage) * 5, 150);
        if (q === "")
            return 1 + boost;

        const m = Math.max(
            root.matchText(q, app.name),
            root.matchText(q, app.genericName) * 0.6,
            ...(app.keywords ?? []).map(k => root.matchText(q, k) * 0.5),
            // Comments are long prose; only count real substring hits.
            (app.comment ?? "").toLowerCase().includes(q) ? 150 : 0);
        return m > 0 ? m + boost : 0;
    }

    // Desktop actions reachable straight from the app list: one side of a
    // word split of `q` matches the app and the other the action, so
    // "brave inc" and "inc brave" both find Brave's "New Incognito Window".
    // Scored as the average of both halves so a full-query app match still
    // ranks above it.
    function actionMatches(entries: var, q: string, usage: var): var {
        const words = q.split(/\s+/);
        if (words.length < 2)
            return [];
        const out = [];
        for (const app of entries) {
            const actions = Array.from(app.actions ?? []);
            if (actions.length === 0)
                continue;
            const best = new Array(actions.length).fill(0);
            for (let k = 1; k < words.length; k++) {
                const head = words.slice(0, k).join(" ");
                const tail = words.slice(k).join(" ");
                for (const [appPart, actPart] of [[head, tail], [tail, head]]) {
                    const appScore = root.score(app, appPart, usage);
                    if (appScore <= 0)
                        continue;
                    actions.forEach((a, i) => {
                        const m = root.matchText(actPart, a.name);
                        if (m > 0)
                            best[i] = Math.max(best[i], (appScore + m) / 2);
                    });
                }
            }
            actions.forEach((a, i) => {
                if (best[i] > 0)
                    out.push({ item: a, app: app, score: best[i] });
            });
        }
        return out;
    }

    // ---- actions -------------------------------------------------------

    function open(): void {
        const mon = Hyprland.focusedMonitor?.name;
        root.screen = Quickshell.screens.find(s => s.name === mon) ?? root.screen;
        root.actionsFor = null;
        searchField.text = "";
        list.currentIndex = 0;
        root.visible = true;
        searchField.forceActiveFocus();
        openAnim.restart();
    }

    function close(): void {
        root.visible = false;
    }

    function toggle(): void {
        root.visible ? root.close() : root.open();
    }

    // `row` is a { item, app } row. Actions inherit Terminal= and the
    // working directory from their app.
    function launch(row: var): void {
        if (!row)
            return;
        if (root.commandMode) {
            root.runCommand(row.item);
            return;
        }
        const item = row.item;
        const app = row.app;
        if (app.runInTerminal)
            Quickshell.execDetached({
                command: [...root.terminal, ...item.command],
                workingDirectory: app.workingDirectory
            });
        else
            item.execute();
        usageStore.record(app.id);
        root.close();
    }

    // Goes through a Process rather than Quickshell.execDetached(): arrays
    // from model data get matched to execDetached's ProcessContext overload
    // and arrive with an empty command (see SystemPopup.qml).
    function runCommand(cmd: var): void {
        usageStore.record(`:${cmd.name}`);
        root.close();
        commandProc.command = Array.from(cmd.command, String);
        commandProc.startDetached();
    }

    Process {
        id: commandProc
    }

    // Only app rows (not actions or commands) open the actions view.
    function hasActions(row: var): bool {
        return !root.actionsFor && !!row?.app && row.item === row.app
            && (row.app.actions?.length ?? 0) > 0;
    }

    function openActions(row: var): bool {
        if (!root.hasActions(row))
            return false;
        root.savedQuery = searchField.text;
        root.actionsFor = row.app;
        searchField.text = "";
        return true;
    }

    function closeActions(): bool {
        if (!root.actionsFor)
            return false;
        const prev = root.actionsFor;
        root.actionsFor = null;
        searchField.text = root.savedQuery;
        list.currentIndex = Math.max(0, root.rows.findIndex(r => r.item === prev));
        return true;
    }

    function move(delta: int): void {
        if (list.count === 0)
            return;
        list.currentIndex = Math.max(0, Math.min(list.count - 1, list.currentIndex + delta));
    }

    IpcHandler {
        target: "launcher"

        function toggle(): void {
            root.toggle();
        }
    }

    // ---- persisted usage -----------------------------------------------

    FileView {
        id: usageFile
        path: Quickshell.statePath("launcher.json")
        atomicWrites: true

        // First run: no file yet, create it with the defaults.
        onLoadFailed: err => {
            if (err === FileViewError.FileNotFound)
                writeAdapter();
        }

        JsonAdapter {
            id: usageStore

            // { "<desktop id>" | ":<command>": { "count": n, "last": epochMs } }
            property var usage: ({})

            function record(id: string): void {
                const u = Object.assign({}, usage);
                const prev = u[id] ?? { count: 0, last: 0 };
                u[id] = { count: prev.count + 1, last: Date.now() };
                usage = u;
                usageFile.writeAdapter();
            }
        }
    }

    // ---- UI ------------------------------------------------------------

    // Dimmed backdrop; clicking it closes the launcher.
    Rectangle {
        anchors.fill: parent
        color: "#80000000"

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: 600
        height: 460
        radius: Theme.rounding
        color: Theme.bg
        // Accent border signals command mode.
        border.color: root.commandMode ? Theme.magenta : Theme.border
        border.width: 1

        Behavior on border.color {
            ColorAnimation { duration: 120; easing.type: Easing.OutCubic }
        }

        ParallelAnimation {
            id: openAnim
            NumberAnimation { target: card; property: "opacity"; from: 0; to: 1; duration: 120; easing.type: Easing.OutCubic }
            NumberAnimation { target: card; property: "scale"; from: 0.96; to: 1; duration: 120; easing.type: Easing.OutCubic }
        }

        // Swallow clicks on the card so they don't reach the backdrop.
        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Theme.padding
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Text {
                    // nf-fa-arrow_left / nf-fa-terminal / nf-fa-search
                    text: root.actionsFor ? "\uF060" : root.commandMode ? "\uF120" : "\uF002"
                    color: Theme.blue
                    font.family: Theme.fontFamily
                    font.pixelSize: 16

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -6
                        enabled: root.actionsFor !== null
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.closeActions()
                    }
                }

                TextInput {
                    id: searchField
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: Theme.fontFamily
                    font.pixelSize: 16
                    color: Theme.fg
                    selectionColor: Theme.bgHighlight
                    clip: true

                    onTextChanged: list.currentIndex = 0

                    Keys.onPressed: event => {
                        const ctrl = event.modifiers & Qt.ControlModifier;
                        switch (event.key) {
                        case Qt.Key_Escape:
                            if (!root.closeActions())
                                root.close();
                            break;
                        case Qt.Key_Return:
                        case Qt.Key_Enter:
                            if (event.modifiers & Qt.ShiftModifier)
                                root.openActions(list.currentItem?.modelData);
                            else
                                root.launch(list.currentItem?.modelData);
                            break;
                        // Right/Left/Backspace only navigate when they'd
                        // otherwise be a no-op in the text field.
                        case Qt.Key_Right:
                            if (searchField.cursorPosition !== searchField.text.length
                                || !root.openActions(list.currentItem?.modelData))
                                return;
                            break;
                        case Qt.Key_Left:
                            if (searchField.cursorPosition !== 0 || !root.closeActions())
                                return;
                            break;
                        case Qt.Key_Backspace:
                            if (searchField.text !== "" || !root.closeActions())
                                return;
                            break;
                        case Qt.Key_Down:
                        case Qt.Key_Tab:
                            root.move(1);
                            break;
                        case Qt.Key_Up:
                        case Qt.Key_Backtab:
                            root.move(-1);
                            break;
                        case Qt.Key_PageDown:
                            root.move(8);
                            break;
                        case Qt.Key_PageUp:
                            root.move(-8);
                            break;
                        case Qt.Key_N:
                        case Qt.Key_J:
                            if (!ctrl)
                                return;
                            root.move(1);
                            break;
                        case Qt.Key_P:
                        case Qt.Key_K:
                            if (!ctrl)
                                return;
                            root.move(-1);
                            break;
                        default:
                            return;
                        }
                        event.accepted = true;
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.actionsFor ? `${root.actionsFor.name} actions…` : "Search apps…  (: for commands)"
                        color: Theme.fgDim
                        visible: searchField.text === ""
                        font: searchField.font
                    }
                }

                Text {
                    text: list.count
                    color: Theme.fgDim
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Theme.bgAlt
            }

            ListView {
                id: list
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                currentIndex: 0
                model: root.rows
                boundsBehavior: Flickable.StopAtBounds

                onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

                Text {
                    anchors.centerIn: parent
                    visible: list.count === 0
                    text: root.actionsFor ? "No matching actions"
                        : root.commandMode ? "No matching commands"
                        : "No matching apps"
                    color: Theme.fgDim
                    font.family: Theme.fontFamily
                    font.pixelSize: 14
                }

                delegate: Rectangle {
                    id: row
                    required property var modelData
                    readonly property var item: modelData.item
                    readonly property var app: modelData.app
                    required property int index

                    readonly property bool selected: ListView.isCurrentItem
                    // Actions have no description of their own; show the app.
                    readonly property string subtitle: root.commandMode ? item.description
                        : item !== app ? app.name
                        : item.genericName || item.comment || ""

                    width: list.width
                    height: 48
                    radius: Theme.rounding / 2
                    color: selected ? Theme.bgHighlight
                        : hover.containsMouse ? Theme.bgAlt
                        : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 12

                        Text {
                            visible: root.commandMode
                            Layout.preferredWidth: 28
                            horizontalAlignment: Text.AlignHCenter
                            text: row.item.glyph ?? ""
                            color: row.selected ? (row.item.accent ?? Theme.blue) : Theme.fgDim
                            font.family: Theme.fontFamily
                            font.pixelSize: 20
                        }

                        IconImage {
                            visible: !root.commandMode
                            implicitSize: 28
                            source: root.commandMode ? "" : Quickshell.iconPath(
                                row.item.icon || row.app?.icon || "",
                                "application-x-executable")
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                Layout.fillWidth: true
                                text: root.commandMode ? `:${row.item.name}` : row.item.name
                                color: row.selected ? Theme.blue : Theme.fg
                                font.family: Theme.fontFamily
                                font.pixelSize: 14
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                visible: row.subtitle !== ""
                                text: row.subtitle
                                color: Theme.fgDim
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }
                        }

                        Text {
                            visible: row.app?.runInTerminal ?? false
                            text: "" // nf-fa-terminal
                            color: Theme.fgDim
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                        }

                        Text {
                            visible: root.hasActions(row.modelData)
                            text: "" // nf-fa-chevron_right
                            color: row.selected ? Theme.blue : Theme.fgDim
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                        }
                    }

                    MouseArea {
                        id: hover
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton)
                                root.openActions(row.modelData);
                            else
                                root.launch(row.modelData);
                        }
                    }
                }
            }
        }
    }
}
