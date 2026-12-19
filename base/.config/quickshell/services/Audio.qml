pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// Wraps the default Pipewire sink/source and application playback streams
// so widgets can bind to Audio.volume / Audio.muted / Audio.streams without
// each tracking Pipewire objects.
Singleton {
    id: root

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
    readonly property bool ready: sink?.ready ?? false
    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? false

    // Per-application playback streams (Stream/Output/Audio).
    readonly property list<PwNode> streams: Pipewire.nodes.values
        .filter(n => n.type === PwNodeType.AudioOutStream)

    // Hardware devices that can be picked as the default output/input.
    readonly property list<PwNode> sinks: Pipewire.nodes.values
        .filter(n => n.audio && !n.isStream && n.isSink)
    readonly property list<PwNode> sources: Pipewire.nodes.values
        .filter(n => n.audio && !n.isStream && !n.isSink)

    // Choices for the output/input pickers, GNOME style: devices whose jack
    // is unplugged are hidden, and outputs that only exist in another card
    // profile (e.g. Speaker vs Headphones on UCM laptops) are offered too.
    // Entries are { name, node } or, for the latter, { name, node: null,
    // deviceId, profile, routeDevice }.
    readonly property var outputs: root.choices(root.sinks, root.sink, "Output")
    readonly property var inputs: root.choices(root.sources, root.source, "Input")

    // Set while a picker is open, to poll for jacks being (un)plugged.
    property bool watching: false

    // Card profiles and routes (ports), parsed from pw-dump; Quickshell
    // doesn't expose them. Keyed by pipewire device id.
    property var devices: ({})

    // Profile switch in flight: the node to make default once it appears.
    property var pending: null

    // Pipewire node properties are only populated while tracked.
    PwObjectTracker {
        objects: [root.sink, root.source, ...root.streams, ...root.sinks, ...root.sources]
    }

    onSinksChanged: root.refresh()
    onSourcesChanged: root.refresh()

    function nodeName(node: PwNode): string {
        return node?.description || node?.nickname || node?.name || "";
    }

    // Asks pipewire to make `node` the default sink or source.
    function setDefault(node: PwNode): void {
        if (node.isSink)
            Pipewire.preferredDefaultAudioSink = node;
        else
            Pipewire.preferredDefaultAudioSource = node;
    }

    // Makes a picker entry the default, switching card profile first if
    // its output/input doesn't exist in the current one.
    function select(entry: var): void {
        if (entry.node) {
            root.setDefault(entry.node);
            return;
        }
        root.pending = entry;
        profileProc.command = ["wpctl", "set-profile", String(entry.deviceId), String(entry.profile)];
        profileProc.running = true;
        pendingTimer.ticks = 0;
        pendingTimer.restart();
    }

    function refresh(): void {
        if (!dump.running)
            dump.running = true;
    }

    // The card route a node plays to/records from, or null if unknown.
    function nodeRoute(node: PwNode): var {
        const dev = root.devices[node.properties?.["device.id"]];
        const pd = Number(node.properties?.["card.profile.device"]);
        return dev?.routes.find(r => r.devices?.includes(pd) && r.profiles?.includes(dev.active)) ?? null;
    }

    function choices(nodes: list<PwNode>, current: PwNode, direction: string): var {
        const list = nodes
            .filter(n => n === current || root.nodeRoute(n)?.available !== "no")
            .map(n => ({ name: root.nodeName(n), node: n }));

        for (const [id, dev] of Object.entries(root.devices)) {
            for (const r of dev.routes) {
                if (r.direction !== direction || r.available === "no" || !r.profiles?.length
                        || r.profiles.includes(dev.active))
                    continue;
                const best = r.profiles
                    .map(i => dev.profiles[i])
                    .filter(p => p && p.available !== "no")
                    .sort((a, b) => b.priority - a.priority)[0];
                if (best)
                    list.push({
                        name: `${dev.description} ${r.description}`,
                        node: null,
                        deviceId: Number(id),
                        profile: best.index,
                        routeDevice: r.devices?.[0]
                    });
            }
        }
        return list;
    }

    Process {
        id: dump
        running: true
        command: ["pw-dump"]
        stdout: StdioCollector {
            onStreamFinished: {
                let objects;
                try {
                    objects = JSON.parse(text);
                } catch (e) {
                    return;
                }
                const devices = {};
                for (const o of objects) {
                    if (o.type !== "PipeWire:Interface:Device")
                        continue;
                    const params = o.info?.params ?? {};
                    const profiles = {};
                    for (const p of params.EnumProfile ?? [])
                        profiles[p.index] = p;
                    devices[o.id] = {
                        description: o.info?.props?.["device.description"] ?? "",
                        active: params.Profile?.[0]?.index ?? -1,
                        profiles: profiles,
                        routes: params.EnumRoute ?? []
                    };
                }
                root.devices = devices;
            }
        }
    }

    Timer {
        interval: 2000
        repeat: true
        running: root.watching
        onTriggered: root.refresh()
    }

    Process {
        id: profileProc
    }

    // After a profile switch the new node shows up asynchronously, and its
    // properties only once it is tracked, so look for it for a few seconds.
    Timer {
        id: pendingTimer

        property int ticks: 0

        interval: 200
        repeat: true
        onTriggered: {
            const p = root.pending;
            const nodes = p?.routeDevice === undefined ? [] : [...root.sinks, ...root.sources];
            const node = nodes.find(n => String(n.properties?.["device.id"]) === String(p.deviceId)
                && Number(n.properties?.["card.profile.device"]) === p.routeDevice);
            if (node)
                root.setDefault(node);
            if (node || ++ticks >= 25) {
                root.pending = null;
                stop();
            }
        }
    }

    function setNodeVolume(node: PwNode, v: real): void {
        if (node?.ready && node.audio)
            node.audio.volume = Math.max(0, Math.min(1, v));
    }

    function toggleNodeMute(node: PwNode): void {
        if (node?.ready && node.audio)
            node.audio.muted = !node.audio.muted;
    }

    function setVolume(v: real): void {
        root.setNodeVolume(root.sink, v);
    }

    function increment(step: real): void {
        root.setVolume(root.volume + step);
    }

    function toggleMute(): void {
        root.toggleNodeMute(root.sink);
    }
}
