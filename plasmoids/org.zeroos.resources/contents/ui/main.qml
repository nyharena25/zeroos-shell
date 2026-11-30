// ZeroOS status bar: resource chips (docs/os/components/zeroos-status-bar.md, OS-38, OS-40).
// CPU and RAM come from ksystemstats; the GPU comes from the zeroos-gpu-status helper over
// D-Bus (org.zeroos.GpuStatus1), which never wakes the dGPU. No command runs (OS-64, OS-186).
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

    /** The helper's bus name, object path and interface (zeroos-status-bar.md section 4). */
    readonly property string gpuService: "org.zeroos.GpuStatus1"
    /** GPU state from the helper: "none", "asleep", "unavailable", "active", or "unknown" while
     *  the helper is not running. */
    readonly property string gpuState: gpuWatcher.registered
                                       ? String(root.unwrap(gpu.properties.State, "unknown")) : "unknown"
    /** GPU utilisation in percent; meaningful only when gpuState is "active". */
    readonly property int gpuUtil: root.unwrap(gpu.properties.UtilizationPercent, 0)
    /** Used and total VRAM in MiB; meaningful only when gpuState is "active". */
    readonly property real vramUsedMiB: root.unwrap(gpu.properties.VramUsedMiB, 0)
    readonly property real vramTotalMiB: root.unwrap(gpu.properties.VramTotalMiB, 0)

    /** The plain value of a D-Bus property from the QML D-Bus module, which wraps typed values
     *  (UINT32, STRING, …) in objects with a `value` field; `fallback` while it is unset. */
    function unwrap(v, fallback) {
        if (v === undefined || v === null) {
            return fallback;
        }
        return v.value !== undefined ? v.value : v;
    }

    preferredRepresentation: fullRepresentation
    toolTipMainText: i18n("System resources")
    toolTipSubText: {
        const lines = [i18n("CPU %1", cpu.formattedValue), i18n("RAM %1", ram.formattedValue)];
        lines.push(root.gpuText());
        return lines.join("\n");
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

    Sensors.Sensor { id: cpu; sensorId: "cpu/all/usage"; updateRateLimit: 2000 }
    Sensors.Sensor { id: ram; sensorId: "memory/physical/usedPercent"; updateRateLimit: 2000 }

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

    component Chip: RowLayout {
        id: chip
        property string label
        property string value
        property real fraction: -1     // 0..1 draws the ring; -1 hides it
        property color tint: Kirigami.Theme.highlightColor
        spacing: Kirigami.Units.smallSpacing

        Canvas {
            id: ring
            visible: chip.fraction >= 0
            Layout.preferredWidth: Kirigami.Units.iconSizes.small
            Layout.preferredHeight: Kirigami.Units.iconSizes.small
            property real f: Math.max(0, Math.min(1, chip.fraction))
            onFChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                const r = width / 2 - 1.5;
                ctx.reset();
                ctx.lineWidth = 2;
                ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.12);
                ctx.beginPath(); ctx.arc(width / 2, height / 2, r, 0, 2 * Math.PI); ctx.stroke();
                ctx.strokeStyle = chip.tint;
                ctx.beginPath();
                ctx.arc(width / 2, height / 2, r, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * f);
                ctx.stroke();
            }
        }
        PC3.Label { text: chip.label; opacity: 0.7 }
        PC3.Label { text: chip.value; font.features: { "tnum": 1 } }
    }

    fullRepresentation: RowLayout {
        spacing: Kirigami.Units.largeSpacing
        Layout.minimumWidth: implicitWidth

        Chip { label: i18n("CPU"); value: Math.round(cpu.value || 0) + "%"; fraction: (cpu.value || 0) / 100 }
        Chip { label: i18n("RAM"); value: Math.round(ram.value || 0) + "%"; fraction: (ram.value || 0) / 100 }
        Chip {
            label: i18n("GPU")
            value: root.gpuState === "active" ? root.gpuUtil + "%"
                 : root.gpuState === "asleep" ? i18n("asleep") : "—"
            fraction: root.gpuState === "active" ? root.gpuUtil / 100 : -1
        }
        Chip {
            visible: root.gpuState === "active" && root.vramTotalMiB > 0
            label: i18n("VRAM")
            value: (root.vramUsedMiB / 1024).toFixed(1) + "G"
            fraction: root.vramTotalMiB > 0 ? root.vramUsedMiB / root.vramTotalMiB : -1
            tint: "#5EEAD4"
        }
    }
}
