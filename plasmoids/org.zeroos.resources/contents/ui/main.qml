// ZeroOS status bar: resource chips and the Hardware Monitor popover
// (docs/os/components/zeroos-status-bar.md version 2, section 17; OS-38, OS-40, OS-187, OS-221).
// CPU, RAM and temperature come from ksystemstats; the GPU comes from the zeroos-gpu-status helper
// over D-Bus (org.zeroos.GpuStatus1), which never wakes the dGPU. The popover keeps 60 s of each
// figure in memory only and adds no NVML call: its GPU history is filled from the values the
// helper already publishes (OS-187). No command runs (OS-64, OS-186).
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.ksysguard.sensors as Sensors
import org.kde.plasma.workspace.dbus as DBus

PlasmoidItem {
    id: root

    /** The helper's bus name (zeroos-status-bar.md section 4). */
    readonly property string gpuService: "org.zeroos.GpuStatus1"
    /** GPU state from the helper: "none", "asleep", "unavailable", "active", or "unknown" while
     *  the helper is not running. */
    readonly property string gpuState: gpuWatcher.registered
                                       ? String(root.unwrap(gpu.properties.State, "unknown")) : "unknown"
    /** GPU utilisation in percent; meaningful only when gpuState is "active". */
    readonly property int gpuUtil: root.unwrap(gpu.properties.UtilizationPercent, 0)
    /** Used VRAM in MiB; meaningful only when gpuState is "active". */
    readonly property real vramUsedMiB: root.unwrap(gpu.properties.VramUsedMiB, 0)
    /** Total VRAM in MiB; meaningful only when gpuState is "active". */
    readonly property real vramTotalMiB: root.unwrap(gpu.properties.VramTotalMiB, 0)
    /** CPU temperature in °C (hottest core, the closest figure to the package temperature), or
     *  NaN while the sensor has no value (V-SH64). */
    readonly property real tempC: temp.value === undefined || temp.value === null ? NaN : Number(temp.value)
    /** RAM used in GiB, from bytes. */
    readonly property real ramUsedGiB: (ramUsed.value || 0) / 1073741824
    /** RAM total in GiB, from bytes. */
    readonly property real ramTotalGiB: (ramTotal.value || 0) / 1073741824

    /** Number of samples kept per figure: 60 s at one sample every 2 s (OS-221). */
    readonly property int historyLength: 30
    /** Last 60 s of each figure, oldest first, in memory only (OS-221). Values are percent,
     *  except temp in °C; the GPU history holds -1 while the dGPU is not awake. */
    property var history: ({ cpu: [], ram: [], gpu: [], temp: [] })

    /** The plain value of a D-Bus property from the QML D-Bus module, which wraps typed values
     *  in objects with a `value` field; `fallback` while it is unset. */
    function unwrap(v, fallback) {
        if (v === undefined || v === null) {
            return fallback;
        }
        return v.value !== undefined ? v.value : v;
    }

    /** Appends one sample of every figure and drops the oldest past historyLength. */
    function sample() {
        const h = root.history;
        const push = (list, v) => { list.push(v); if (list.length > root.historyLength) list.shift(); };
        push(h.cpu, cpu.value || 0);
        push(h.ram, ram.value || 0);
        push(h.gpu, root.gpuState === "active" ? root.gpuUtil : -1);
        push(h.temp, isNaN(root.tempC) ? 0 : root.tempC);
        root.history = h;
        root.historyChanged();
    }

    /** Colour of a temperature reading: cyan at 40 °C or below, amber at 90 °C or above. */
    function tempColor(c) {
        const t = Math.max(0, Math.min(1, (c - 40) / 50));
        return Qt.rgba((34 + (251 - 34) * t) / 255, (211 + (191 - 211) * t) / 255, (238 + (36 - 238) * t) / 255, 1);
    }

    /** The GPU line of the tooltip, one text per helper state (design section 13). */
    function gpuText() {
        switch (root.gpuState) {
        case "active":
            return i18n("GPU %1 % · VRAM %2 / %3 GiB", root.gpuUtil,
                        (root.vramUsedMiB / 1024).toFixed(1), (root.vramTotalMiB / 1024).toFixed(0));
        case "asleep": return i18n("GPU asleep (not woken to read it)");
        case "unavailable": return i18n("GPU awake, no reading available");
        case "none": return i18n("No NVIDIA GPU");
        default: return i18n("GPU …");
        }
    }

    toolTipMainText: i18n("System resources")
    toolTipSubText: [i18n("CPU %1", cpu.formattedValue), i18n("RAM %1", ram.formattedValue), root.gpuText(),
                     isNaN(root.tempC) ? i18n("Temperature —") : i18n("Temperature %1 °C", Math.round(root.tempC))].join("\n")

    Sensors.Sensor { id: cpu; sensorId: "cpu/all/usage"; updateRateLimit: 2000 }
    Sensors.Sensor { id: ram; sensorId: "memory/physical/usedPercent"; updateRateLimit: 2000 }
    Sensors.Sensor { id: ramUsed; sensorId: "memory/physical/used"; updateRateLimit: 2000 }
    Sensors.Sensor { id: ramTotal; sensorId: "memory/physical/total"; updateRateLimit: 60000 }
    Sensors.Sensor { id: temp; sensorId: "cpu/all/maximumTemperature"; updateRateLimit: 2000 }

    // One sample every 2 s, the chips' own update rate.
    Timer { interval: 2000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.sample() }

    // Live properties of the helper: the first GetAll starts it by D-Bus activation, and
    // PropertiesChanged keeps the map current.
    DBus.Properties {
        id: gpu
        busType: DBus.BusType.Session
        service: root.gpuService
        path: "/org/zeroos/GpuStatus"
        iface: "org.zeroos.GpuStatus1"
    }

    // Re-reads every property when the helper (re)appears on the bus.
    DBus.DBusServiceWatcher {
        id: gpuWatcher
        busType: DBus.BusType.Session
        watchedService: root.gpuService
        onRegisteredChanged: if (registered) gpu.updateAll()
    }

    /** A ring showing a fraction from 0 to 1 in a tint. */
    component Ring: Canvas {
        /** Fraction drawn, 0..1. */
        property real fraction: 0
        /** Colour of the filled arc. */
        property color tint: Kirigami.Theme.highlightColor
        implicitWidth: Kirigami.Units.iconSizes.small
        implicitHeight: implicitWidth
        onFractionChanged: requestPaint()
        onTintChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            const r = width / 2 - 1.5;
            const f = Math.max(0, Math.min(1, fraction));
            ctx.reset();
            ctx.lineWidth = 2;
            ctx.strokeStyle = Qt.alpha(Kirigami.Theme.textColor, 0.14);
            ctx.beginPath(); ctx.arc(width / 2, height / 2, r, 0, 2 * Math.PI); ctx.stroke();
            ctx.strokeStyle = tint;
            ctx.lineCap = "round";
            ctx.beginPath(); ctx.arc(width / 2, height / 2, r, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * f); ctx.stroke();
        }
    }

    /** A small thermometer filled to a temperature, from 30 °C (empty) to 100 °C (full). */
    component Thermometer: Canvas {
        /** Temperature drawn, in °C; NaN draws an empty tube. */
        property real celsius: NaN
        implicitWidth: Math.round(Kirigami.Units.iconSizes.small * 0.55)
        implicitHeight: Kirigami.Units.iconSizes.small
        onCelsiusChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            const w = width, h = height, bulb = w / 2, cx = w / 2;
            const f = isNaN(celsius) ? 0 : Math.max(0, Math.min(1, (celsius - 30) / 70));
            ctx.reset();
            ctx.fillStyle = Qt.alpha(Kirigami.Theme.textColor, 0.14);
            ctx.fillRect(cx - w / 5, 1, 2 * w / 5, h - bulb);
            ctx.beginPath(); ctx.arc(cx, h - bulb, bulb - 0.5, 0, 2 * Math.PI); ctx.fill();
            ctx.fillStyle = root.tempColor(isNaN(celsius) ? 30 : celsius);
            const top = 1 + (h - bulb - 1) * (1 - f);
            ctx.fillRect(cx - w / 5 + 0.5, top, 2 * w / 5 - 1, h - bulb - top);
            ctx.beginPath(); ctx.arc(cx, h - bulb, bulb - 1.5, 0, 2 * Math.PI); ctx.fill();
        }
    }

    /** One chip of the bar: an indicator, a label and a value. */
    component Chip: RowLayout {
        id: chip
        /** Short name, for example "CPU". */
        property string label
        /** Value text, for example "12%". */
        property string value
        /** Indicator items shown before the label. */
        default property alias indicator: box.data
        spacing: Kirigami.Units.smallSpacing
        Item {
            id: box
            implicitWidth: Kirigami.Units.iconSizes.small
            implicitHeight: Kirigami.Units.iconSizes.small
        }
        PC3.Label { text: chip.label; opacity: 0.7 }
        PC3.Label { text: chip.value; font.features: { "tnum": 1 } }
    }

    compactRepresentation: MouseArea {
        Layout.minimumWidth: chips.implicitWidth
        onClicked: root.expanded = !root.expanded

        RowLayout {
            id: chips
            anchors.centerIn: parent
            spacing: Kirigami.Units.largeSpacing

            Chip {
                label: i18n("CPU"); value: Math.round(cpu.value || 0) + "%"
                Ring { anchors.centerIn: parent; fraction: (cpu.value || 0) / 100 }
            }
            Chip {
                label: i18n("RAM"); value: root.ramUsedGiB.toFixed(1) + "G"
                Ring { anchors.centerIn: parent; fraction: (ram.value || 0) / 100 }
            }
            Chip {
                label: root.gpuState === "active" ? "4060" : i18n("GPU")
                value: root.gpuState === "active" ? root.gpuUtil + "%"
                     : root.gpuState === "asleep" ? i18n("asleep") : "—"
                Ring {
                    anchors.centerIn: parent
                    visible: root.gpuState === "active"
                    fraction: root.gpuUtil / 100
                    tint: "#22d3ee"
                }
                Rectangle {   // calm green dot while the dGPU sleeps (OS-40)
                    anchors.centerIn: parent
                    visible: root.gpuState !== "active"
                    width: Kirigami.Units.smallSpacing * 2; height: width; radius: width / 2
                    color: root.gpuState === "asleep" ? "#34d399" : Kirigami.Theme.disabledTextColor
                }
            }
            Chip {
                label: i18n("Temp"); value: isNaN(root.tempC) ? "—" : Math.round(root.tempC) + "°C"
                Thermometer { anchors.centerIn: parent; celsius: root.tempC }
            }
        }
    }

    /** One cell of the Hardware Monitor: title, current value and a 60 s area chart. */
    component Graph: ColumnLayout {
        id: graph
        /** Title, for example "CPU". */
        property string title
        /** Current value text. */
        property string value
        /** Samples, oldest first; negative samples are drawn as gaps. */
        property var samples: []
        /** Value at the top of the chart. */
        property real maximum: 100
        /** Colour of the line and area. */
        property color tint: Kirigami.Theme.highlightColor
        spacing: Kirigami.Units.smallSpacing
        RowLayout {
            PC3.Label { text: graph.title; opacity: 0.7; Layout.fillWidth: true }
            PC3.Label { text: graph.value; font.features: { "tnum": 1 }; font.bold: true }
        }
        Canvas {
            id: chart
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 3
            Connections { target: root; function onHistoryChanged() { chart.requestPaint(); } }
            onPaint: {
                const ctx = getContext("2d");
                const s = graph.samples, n = root.historyLength;
                ctx.reset();
                ctx.strokeStyle = Qt.alpha(Kirigami.Theme.textColor, 0.08);
                ctx.strokeRect(0.5, 0.5, width - 1, height - 1);
                if (!s || s.length < 2) return;
                const x = (i) => (n - s.length + i) * (width - 1) / (n - 1);
                const y = (v) => height - 1 - Math.max(0, Math.min(1, v / graph.maximum)) * (height - 2);
                ctx.lineWidth = 1.5;
                ctx.strokeStyle = graph.tint;
                ctx.fillStyle = Qt.alpha(graph.tint, 0.18);
                let run = [];
                const flush = () => {
                    if (run.length > 1) {
                        ctx.beginPath(); ctx.moveTo(x(run[0]), height - 1);
                        run.forEach(i => ctx.lineTo(x(i), y(s[i])));
                        ctx.lineTo(x(run[run.length - 1]), height - 1); ctx.closePath(); ctx.fill();
                        ctx.beginPath();
                        run.forEach((i, k) => k ? ctx.lineTo(x(i), y(s[i])) : ctx.moveTo(x(i), y(s[i])));
                        ctx.stroke();
                    }
                    run = [];
                };
                for (let i = 0; i < s.length; ++i) { if (s[i] < 0) flush(); else run.push(i); }
                flush();
            }
        }
    }

    fullRepresentation: ColumnLayout {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 24
        spacing: Kirigami.Units.largeSpacing

        Kirigami.Heading { level: 3; text: i18n("Hardware Monitor") }
        GridLayout {
            columns: 2
            columnSpacing: Kirigami.Units.largeSpacing
            rowSpacing: Kirigami.Units.largeSpacing
            Layout.fillWidth: true
            Graph {
                Layout.fillWidth: true
                title: i18n("CPU"); value: Math.round(cpu.value || 0) + " %"
                samples: root.history.cpu
            }
            Graph {
                Layout.fillWidth: true
                title: i18n("RAM"); value: i18n("%1 / %2 GiB", root.ramUsedGiB.toFixed(1), root.ramTotalGiB.toFixed(0))
                samples: root.history.ram
            }
            Graph {
                Layout.fillWidth: true
                title: i18n("GPU")
                value: root.gpuState === "active" ? i18n("%1 % · %2 GiB", root.gpuUtil, (root.vramUsedMiB / 1024).toFixed(1))
                     : root.gpuState === "asleep" ? i18n("asleep") : "—"
                samples: root.history.gpu
                tint: "#22d3ee"
            }
            Graph {
                Layout.fillWidth: true
                title: i18n("Temperature"); value: isNaN(root.tempC) ? "—" : Math.round(root.tempC) + " °C"
                samples: root.history.temp
                tint: root.tempColor(isNaN(root.tempC) ? 30 : root.tempC)
            }
        }
        PC3.Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            opacity: 0.6
            text: i18n("Last 60 seconds, kept in memory only. The GPU is read only while it is already awake.")
        }
    }
}
