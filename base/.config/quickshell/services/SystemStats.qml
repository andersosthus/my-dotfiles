pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Polls /proc/stat and /proc/meminfo so widgets can bind to
// SystemStats.cpu / SystemStats.mem (both 0.0–1.0).
//
// Also exposes per-core detail for the CPU popup: `cores` is a list of
// { coreId, threads: [usage 0.0–1.0, ...], temp: °C or NaN }, and
// `cpuTemp` is the package temperature and `avgTemp` the mean of the
// per-core sensors, falling back to `cpuTemp` (both NaN with no sensor).
Singleton {
    id: root

    property real cpu: 0
    property real mem: 0

    // Per logical CPU usage, indexed by CPU number.
    property var threads: []
    // Logical CPU number -> physical core id (from sysfs topology).
    property var coreOf: ({})
    // Physical core id -> °C, plus the package/die temperature.
    property var coreTemps: ({})
    property real cpuTemp: NaN
    readonly property real avgTemp: {
        const t = Object.values(root.coreTemps);
        return t.length > 0 ? t.reduce((a, b) => a + b, 0) / t.length : root.cpuTemp;
    }

    // Threads grouped by physical core, in order of first appearance.
    readonly property var cores: {
        const byCore = {};
        const order = [];
        root.threads.forEach((usage, cpu) => {
            const id = root.coreOf[cpu] ?? cpu;
            if (!(id in byCore)) {
                byCore[id] = [];
                order.push(id);
            }
            byCore[id].push(usage);
        });
        return order.map(id => ({
                    coreId: id,
                    threads: byCore[id],
                    temp: root.coreTemps[id] ?? NaN
                }));
    }

    // Previous /proc/stat totals per line ("cpu", "cpu0", ...) — usage is
    // the delta between samples.
    property var last: ({})

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            stat.reload();
            meminfo.reload();
            if (!temps.running)
                temps.running = true;
        }
    }

    FileView {
        id: stat
        path: "/proc/stat"
        onLoaded: {
            const re = /^(cpu\d*)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)/gm;
            const next = {};
            const threads = [];
            let m;
            while ((m = re.exec(text())) !== null) {
                const v = m.slice(2).map(Number);
                const idle = v[3] + v[4]; // idle + iowait
                const total = v.reduce((a, b) => a + b, 0);
                const prev = root.last[m[1]];
                const dTotal = prev ? total - prev.total : 0;
                const usage = dTotal > 0 ? 1 - (idle - prev.idle) / dTotal : 0;
                next[m[1]] = { total, idle };

                if (m[1] === "cpu") {
                    if (prev)
                        root.cpu = usage;
                } else {
                    threads[Number(m[1].slice(3))] = usage;
                }
            }
            root.last = next;
            root.threads = threads;
        }
    }

    FileView {
        id: meminfo
        path: "/proc/meminfo"
        onLoaded: {
            const t = text();
            const total = Number(t.match(/MemTotal:\s*(\d+)/)?.[1] ?? 0);
            const avail = Number(t.match(/MemAvailable:\s*(\d+)/)?.[1] ?? 0);
            if (total > 0)
                root.mem = (total - avail) / total;
        }
    }

    // Topology never changes at runtime — read it once.
    Process {
        running: true
        command: ["sh", "-c", "for d in /sys/devices/system/cpu/cpu[0-9]*; do echo \"${d##*cpu} $(cat $d/topology/core_id)\"; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const map = {};
                text.trim().split("\n").forEach(line => {
                    const [cpu, core] = line.split(" ").map(Number);
                    if (!isNaN(cpu) && !isNaN(core))
                        map[cpu] = core;
                });
                root.coreOf = map;
            }
        }
    }

    // Prints "<label>\t<millidegrees>" for each sensor of the CPU hwmon
    // driver (Intel coretemp, AMD k10temp/zenpower). hwmon numbering isn't
    // stable across boots, so the device is found by name each time.
    Process {
        id: temps
        command: ["sh", "-c", `
            for n in /sys/class/hwmon/hwmon*/name; do
                case "$(cat "$n")" in coretemp|k10temp|zenpower) ;; *) continue ;; esac
                for i in "\${n%/name}"/temp*_input; do
                    l="\${i%_input}_label"
                    v=$(cat "$i" 2>/dev/null) || continue
                    printf '%s\\t%s\\n' "$(cat "$l" 2>/dev/null || basename "$i")" "$v"
                done
            done`]
        stdout: StdioCollector {
            onStreamFinished: {
                const cores = {};
                let pkg = NaN;
                text.trim().split("\n").forEach(line => {
                    const [label, raw] = line.split("\t");
                    const c = Number(raw) / 1000;
                    if (!label || isNaN(c))
                        return;
                    const core = label.match(/^Core (\d+)$/);
                    if (core)
                        cores[Number(core[1])] = c;
                    else if (isNaN(pkg) && /^(Package id|Tctl|Tdie)/.test(label))
                        pkg = c;
                });
                root.coreTemps = cores;
                root.cpuTemp = pkg;
            }
        }
    }
}
