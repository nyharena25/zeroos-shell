// ZeroOS status bar: resource chips (docs/os/05, OS-38, OS-40).
// CPU and RAM come from ksystemstats; the GPU comes from gpu-status.sh, which never wakes the dGPU.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.ksysguard.sensors as Sensors
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root

    // GPU state parsed from the helper: "none", "asleep", "unavailable" or "active".
    property string gpuState: "unknown"
    property int gpuUtil: 0
    property real vramUsedMiB: 0
    property real vramTotalMiB: 0

    readonly property string gpuCommand: {
        const url = Qt.resolvedUrl("../code/gpu-status.sh").toString();
        return "sh '" + url.replace(/^file:\/\//, "") + "'";
    }

    preferredRepresentation: fullRepresentation
    toolTipMainText: i18n("System resources")
    toolTipSubText: {
        const lines = [i18n("CPU %1", cpu.formattedValue), i18n("RAM %1", ram.formattedValue)];
        lines.push(root.gpuText());
        return lines.join("\n");
    }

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

    P5Support.DataSource {
        id: gpuSource
        engine: "executable"
        interval: 3000
        connectedSources: [root.gpuCommand]
        onNewData: (source, data) => {
            const parts = (data["stdout"] || "").trim().split(/\s+/);
            root.gpuState = parts[0] || "unavailable";
            if (root.gpuState === "active" && parts.length >= 4) {
                root.gpuUtil = parseInt(parts[1]);
                root.vramUsedMiB = parseFloat(parts[2]);
                root.vramTotalMiB = parseFloat(parts[3]);
            }
        }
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
