pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Polls /proc/stat and /proc/meminfo so widgets can bind to
// SystemStats.cpu / SystemStats.mem (both 0.0–1.0).
//
// GPU stats come from amdgpu sysfs: `gpu` (busy, 0.0–1.0), `vram`
// (used/total, 0.0–1.0) and `gpuTemp` (edge °C), for the card with the
// most VRAM so the discrete GPU wins over an iGPU. `hasGpu` is false when
// no amdgpu card is found. `gpuName` / `gpuVendor` are the board's
// name and vendor from lspci (e.g. "Radeon RX 9070 XT 16GB").
//
// Also exposes per-core detail for the CPU popup: `cores` is a list of
// { coreId, threads: [usage 0.0–1.0, ...], temp: °C or NaN }, and
// `cpuTemp` is the package temperature and `avgTemp` the mean of the
// per-core sensors, falling back to `cpuTemp` (both NaN with no sensor).
Singleton {
    id: root

    property real cpu: 0
    property real mem: 0

    property bool hasGpu: false
    property real gpu: 0
    property real vram: 0
    property real gpuTemp: NaN
    property string gpuSlot: ""
    property string gpuName: ""
    property string gpuVendor: ""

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
            if (!gpuStats.running)
                gpuStats.running = true;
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

    // Prints "<busy%> <vram used> <vram total> <edge millidegrees> <pci slot>" for each
    // amdgpu card; the one with the largest VRAM total is used. Card
    // numbering isn't stable across boots, so every card is scanned.
    Process {
        id: gpuStats
        command: ["sh", "-c", `
            for d in /sys/class/drm/card[0-9]*/device; do
                [ -r "$d/gpu_busy_percent" ] || continue
                t=$(cat "$d"/hwmon/hwmon*/temp1_input 2>/dev/null | head -n1)
                echo "$(cat "$d/gpu_busy_percent") $(cat "$d/mem_info_vram_used") $(cat "$d/mem_info_vram_total") \${t:-x} $(basename "$(readlink -f "$d")")"
            done`]
        stdout: StdioCollector {
            onStreamFinished: {
                let best = null;
                text.trim().split("\n").forEach(line => {
                    const fields = line.split(" ");
                    const [busy, used, total, temp] = fields.slice(0, 4).map(Number);
                    if (isNaN(busy) || !(total > 0))
                        return;
                    if (!best || total > best.total)
                        best = { busy, used, total, temp, slot: fields[4] ?? "" };
                });
                root.hasGpu = best !== null;
                if (!best)
                    return;
                root.gpu = best.busy / 100;
                root.vram = best.used / best.total;
                root.gpuTemp = isNaN(best.temp) ? NaN : best.temp / 1000;
                root.gpuSlot = best.slot;
            }
        }
    }

    // The board name only changes if a different card gets picked, so
    // lspci runs once per slot. SDevice/SVendor is the board partner's name
    // ("Radeon RX 9070 XT 16GB"); Device/Vendor, the chip family, is the
    // fallback when the PCI database has no subsystem entry, or only a bare
    // ID ("Device 7e12"). The command is set right before starting: a
    // binding on gpuSlot may not have updated yet when this handler runs,
    // and `lspci -s ""` lists every device.
    onGpuSlotChanged: {
        if (root.gpuSlot === "")
            return;
        gpuInfo.command = ["lspci", "-vmm", "-s", root.gpuSlot];
        gpuInfo.running = true;
    }

    Process {
        id: gpuInfo
        stdout: StdioCollector {
            onStreamFinished: {
                const info = {};
                text.split("\n").forEach(line => {
                    const i = line.indexOf(":\t");
                    if (i > 0)
                        info[line.slice(0, i)] = line.slice(i + 2).trim();
                });
                const named = info.SDevice && !/^Device [0-9a-f]{4}$/.test(info.SDevice);
                root.gpuName = (named ? info.SDevice : info.Device) ?? "";
                root.gpuVendor = (named ? info.SVendor : info.Vendor) ?? "";
            }
        }
    }
}
