// ZeroOS Control Center (docs/os/components/zeroos-control-center.md version 2; OS-207 to OS-210,
// OS-239 to OS-244). In the bar: the network state and the battery. The popup: battery and draw,
// Screenshot, Settings, Lock and Power; volume and brightness; eight tiles (Wi-Fi, Bluetooth,
// tailnet state, power profile, Face Guard, night light, Do Not Disturb, airplane mode); and the
// AI Core, Shield and Access panels. Every control goes through a Plasma or KDE QML module or a
// public D-Bus service; nothing runs a command (OS-64). Emergency Stop asks one confirmation and
// opens Zero's overlay, where its own stop is (OS-241); stopping never asks a password (SR-33).
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCMUtils
import org.kde.plasma.workspace.dbus as DBus
import org.kde.plasma.private.volume as Volume
import org.kde.plasma.private.brightnesscontrolplugin as Brightness
import org.kde.bluezqt as BluezQt
import org.kde.notificationmanager as NotificationManager
import org.zeroos.files

PlasmoidItem {
    id: root

    /** PulseAudio's full volume (PA_VOLUME_NORM): 100 %. */
    readonly property real normalVolume: 65536
    /** Power profiles in the order the tile cycles, with their labels (design section 1). */
    readonly property var profiles: [["power-saver", i18n("Quiet")], ["balanced", i18n("Balanced")], ["performance", i18n("Performance")]]
    /** Wi-Fi and Bluetooth states before airplane mode, restored when it ends; null when off. */
    property var beforeAirplane: null
    /** True while the tailnet explanation is shown. */
    property bool tailnetNoteShown: false
    /** Which footer panel is open: "", "ai", "shield" or "access". */
    property string panel: ""
    /** True while Tailscale's tailscale0 device is up in NetworkManager (OS-242). */
    property bool tailnetUp: false
    /** Battery percentage, or -1 when there is no battery. */
    readonly property int batteryPercent: root.unwrap(battery.properties.IsPresent, false) === true
        ? Math.round(Number(root.unwrap(battery.properties.Percentage, 0))) : -1
    /** True when NetworkManager reports full connectivity (state 70). */
    readonly property bool online: Number(root.unwrap(nm.properties.State, 0)) === 70

    /** The plain value of a D-Bus property from the QML D-Bus module, which wraps typed values. */
    function unwrap(v, fallback) {
        if (v === undefined || v === null) {
            return fallback;
        }
        return v.value !== undefined ? v.value : v;
    }

    /** Sends one fixed D-Bus call on the session bus; failures go to the journal. */
    function call(service, path, iface, member, args) {
        DBus.SessionBus.asyncCall({ service: service, path: path, iface: iface, member: member,
                                    arguments: args || [] }, function() {}, function(reply) {
            console.warn("controlcenter: " + member + " failed: " + (reply.error ? reply.error.message : reply));
        });
    }

    /** Asks NetworkManager whether tailscale0 exists and is activated (device state 100). */
    function readTailnet() {
        DBus.SystemBus.asyncCall({ service: "org.freedesktop.NetworkManager", path: "/org/freedesktop/NetworkManager",
                                   iface: "org.freedesktop.NetworkManager", member: "GetDeviceByIpIface",
                                   arguments: ["tailscale0"] }, function(reply) {
            const path = String(reply && reply.value !== undefined ? reply.value : reply);
            DBus.SystemBus.asyncCall({ service: "org.freedesktop.NetworkManager", path: path,
                                       iface: "org.freedesktop.DBus.Properties", member: "Get",
                                       arguments: ["org.freedesktop.NetworkManager.Device", "State"] }, function(state) {
                root.tailnetUp = Number(root.unwrap(state, 0)) === 100;
            }, function() { root.tailnetUp = false; });
        }, function() { root.tailnetUp = false; });
    }

    /** Index of the active power profile in profiles, or -1. */
    function profileIndex() {
        const active = String(root.unwrap(ppd.properties.ActiveProfile, ""));
        return root.profiles.findIndex(p => p[0] === active);
    }

    /** Turns airplane mode on (radios off, previous states kept) or off (states restored). */
    function setAirplane(on) {
        if (on) {
            root.beforeAirplane = { wifi: root.unwrap(nm.properties.WirelessEnabled, true) === true,
                                    bt: !BluezQt.Manager.bluetoothBlocked };
            nm.properties.WirelessEnabled = false;
            BluezQt.Manager.bluetoothBlocked = true;
        } else {
            const b = root.beforeAirplane || { wifi: true, bt: true };
            nm.properties.WirelessEnabled = b.wifi;
            BluezQt.Manager.bluetoothBlocked = !b.bt;
            root.beforeAirplane = null;
        }
    }

    /** True while notifications are held back (Do Not Disturb). */
    function dndOn() {
        const until = notificationSettings.notificationsInhibitedUntil;
        return until !== undefined && until !== null && !isNaN(until) && until > new Date();
    }

    /** A value of the health report for the Shield, or "unknown" (OS-210). */
    function healthValue(key) {
        if (!Health.available || Health.report[key] === undefined || Health.report[key] === null) {
            return i18n("unknown");
        }
        const v = Health.report[key];
        return Array.isArray(v) ? (v.length === 0 ? i18n("none") : v.join(", ")) : String(v);
    }

    onExpandedChanged: if (root.expanded) { root.readTailnet(); }

    // UPower's combined battery, NetworkManager, power profiles and Zero's status.
    DBus.Properties {
        id: battery
        busType: DBus.BusType.System
        service: "org.freedesktop.UPower"
        path: "/org/freedesktop/UPower/devices/DisplayDevice"
        iface: "org.freedesktop.UPower.Device"
    }
    DBus.Properties {
        id: nm
        busType: DBus.BusType.System
        service: "org.freedesktop.NetworkManager"
        path: "/org/freedesktop/NetworkManager"
        iface: "org.freedesktop.NetworkManager"
    }
    DBus.Properties {
        id: ppd
        busType: DBus.BusType.System
        service: "net.hadess.PowerProfiles"
        path: "/net/hadess/PowerProfiles"
        iface: "net.hadess.PowerProfiles"
    }
    DBus.Properties {
        id: zeroStatus
        busType: DBus.BusType.Session
        // Read only while the core owns its name: asking an absent name logs an error each time.
        service: sessionWatcher.registered ? "org.zeroos.zeroai.Session1" : ""
        path: "/org/zeroos/zeroai/Status"
        iface: "org.zeroos.zeroai.Status1"
    }
    DBus.DBusServiceWatcher {
        id: sessionWatcher
        busType: DBus.BusType.Session
        watchedService: "org.zeroos.zeroai.Session1"
    }
    Brightness.ScreenBrightnessControl { id: brightness; isSilent: false }
    NotificationManager.Settings { id: notificationSettings }

    toolTipMainText: i18n("Control Center")
    toolTipSubText: (root.online ? i18n("Online") : i18n("Offline"))
        + (root.batteryPercent >= 0 ? " · " + i18n("Battery %1 %", root.batteryPercent) : "")

    compactRepresentation: MouseArea {
        Layout.minimumWidth: row.implicitWidth + Kirigami.Units.largeSpacing
        onClicked: root.expanded = !root.expanded
        RowLayout {
            id: row
            anchors.centerIn: parent
            spacing: Kirigami.Units.smallSpacing
            Kirigami.Icon {
                source: root.online ? "network-wireless-connected-100" : "network-wireless-disconnected"
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
            }
            Kirigami.Icon {
                visible: root.batteryPercent >= 0
                source: "battery-" + String(Math.max(0, Math.min(100, Math.round(root.batteryPercent / 10) * 10))).padStart(3, "0")
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
            }
            PC3.Label { visible: root.batteryPercent >= 0; text: root.batteryPercent + "%"; font.features: { "tnum": 1 } }
        }
    }

    /** One tile of the 2×4 grid: icon, title, state, on or off. */
    component Tile: PC3.ToolButton {
        id: tile
        /** Title, for example "Wi-Fi". */
        property string title
        /** State line under the title. */
        property string stateText
        /** True when the feature is on. */
        property bool on: false
        /** Icon name. */
        property string iconName
        Layout.fillWidth: true
        Layout.preferredHeight: Kirigami.Units.gridUnit * 3
        contentItem: RowLayout {
            spacing: Kirigami.Units.smallSpacing
            Kirigami.Icon {
                source: tile.iconName
                Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
            }
            ColumnLayout {
                spacing: 0
                Layout.fillWidth: true
                PC3.Label { text: tile.title; font.bold: true; elide: Text.ElideRight; Layout.fillWidth: true
                            color: tile.on ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor }
                PC3.Label { text: tile.stateText; elide: Text.ElideRight; Layout.fillWidth: true; opacity: 0.8
                            font: Kirigami.Theme.smallFont
                            color: tile.on ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor }
            }
        }
        background: Rectangle {
            radius: Kirigami.Units.cornerRadius
            color: tile.on ? Kirigami.Theme.highlightColor
                 : tile.hovered ? Qt.alpha(Kirigami.Theme.textColor, 0.10) : Qt.alpha(Kirigami.Theme.textColor, 0.05)
            opacity: tile.enabled ? 1 : 0.5
        }
    }

    /** A round header button: icon and tooltip. */
    component RoundButton: PC3.ToolButton {
        /** Tooltip text. */
        property string tip
        display: PC3.AbstractButton.IconOnly
        PC3.ToolTip.text: tip
        PC3.ToolTip.visible: hovered
    }

    fullRepresentation: ColumnLayout {
        Layout.preferredWidth: 364
        spacing: Kirigami.Units.largeSpacing

        // Header: battery and draw, then the four actions.
        RowLayout {
            PC3.Label {
                text: root.batteryPercent >= 0
                      ? i18n("%1 % · %2 W", root.batteryPercent, Number(root.unwrap(battery.properties.EnergyRate, 0)).toFixed(1))
                      : i18n("No battery")
                font.features: { "tnum": 1 }
                Layout.fillWidth: true
            }
            RoundButton { icon.name: "spectacle"; tip: i18n("Screenshot")
                          onClicked: { root.expanded = false; root.call("org.kde.kglobalaccel", "/component/org_kde_spectacle_desktop", "org.kde.kglobalaccel.Component", "invokeShortcut", ["_launch"]); } }
            RoundButton { icon.name: "configure"; tip: i18n("Settings")
                          onClicked: { root.expanded = false; KCMUtils.KCMLauncher.openSystemSettings(""); } }
            RoundButton { icon.name: "system-lock-screen"; tip: i18n("Lock")
                          onClicked: { root.expanded = false; root.call("org.freedesktop.ScreenSaver", "/ScreenSaver", "org.freedesktop.ScreenSaver", "Lock"); } }
            RoundButton { icon.name: "system-shutdown"; tip: i18n("Power")
                          onClicked: { root.expanded = false; root.call("org.kde.LogoutPrompt", "/LogoutPrompt", "org.kde.LogoutPrompt", "promptAll"); } }
        }

        // Sliders.
        RowLayout {
            Kirigami.Icon { source: "audio-volume-high"; Layout.preferredWidth: Kirigami.Units.iconSizes.small; Layout.preferredHeight: Kirigami.Units.iconSizes.small }
            PC3.Slider {
                id: volumeSlider
                Layout.fillWidth: true
                enabled: Volume.PreferredDevice.sink !== null
                from: 0; to: 100; stepSize: 1
                value: Volume.PreferredDevice.sink ? Math.round(Volume.PreferredDevice.sink.volume / root.normalVolume * 100) : 0
                onMoved: if (Volume.PreferredDevice.sink) Volume.PreferredDevice.sink.volume = value / 100 * root.normalVolume
            }
            PC3.Label { text: Volume.PreferredDevice.sink ? Math.round(volumeSlider.value) + "%" : "—"; font.features: { "tnum": 1 }
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 2 }
        }
        RowLayout {
            Kirigami.Icon { source: "brightness-high"; Layout.preferredWidth: Kirigami.Units.iconSizes.small; Layout.preferredHeight: Kirigami.Units.iconSizes.small }
            Repeater {
                id: displays
                model: brightness.displays
                delegate: PC3.Slider {
                    required property string displayName
                    required property int brightness
                    required property int maxBrightness
                    required property int index
                    visible: index === 0
                    Layout.fillWidth: true
                    from: 0; to: maxBrightness; stepSize: 1
                    value: brightness
                    onMoved: root.brightnessControl.setBrightness(displayName, Math.round(value))
                }
            }
            PC3.Label { visible: displays.count === 0; text: i18n("No brightness control"); opacity: 0.6; Layout.fillWidth: true }
        }

        // The 2×4 tiles.
        GridLayout {
            columns: 2
            Layout.fillWidth: true
            columnSpacing: Kirigami.Units.smallSpacing
            rowSpacing: Kirigami.Units.smallSpacing

            Tile {
                title: i18n("Wi-Fi"); iconName: "network-wireless"
                on: root.unwrap(nm.properties.WirelessEnabled, false) === true
                stateText: on ? (root.online ? i18n("Connected") : i18n("On")) : i18n("Off")
                enabled: nm.properties.WirelessHardwareEnabled !== undefined
                onClicked: nm.properties.WirelessEnabled = !on
            }
            Tile {
                title: i18n("Bluetooth"); iconName: "network-bluetooth"
                on: BluezQt.Manager.operational && !BluezQt.Manager.bluetoothBlocked
                stateText: !BluezQt.Manager.operational ? i18n("Not available") : on ? i18n("On") : i18n("Off")
                enabled: BluezQt.Manager.operational
                onClicked: BluezQt.Manager.bluetoothBlocked = on
            }
            Tile {
                title: i18n("Tailnet"); iconName: "network-vpn"
                on: root.tailnetUp
                stateText: root.tailnetUp ? i18n("Connected") : i18n("Not connected")
                onClicked: root.tailnetNoteShown = !root.tailnetNoteShown
            }
            Tile {
                id: profileTile
                title: i18n("Power mode"); iconName: "speedometer"
                /** Index of the active profile, or -1. */
                readonly property int current: root.profileIndex()
                on: current === 2
                stateText: current >= 0 ? root.profiles[current][1] : i18n("Not available")
                enabled: current >= 0
                onClicked: ppd.properties.ActiveProfile = root.profiles[(profileTile.current + 1) % root.profiles.length][0]
            }
            Tile {
                // Face Guard (AG-256) waits for the presence design; turning it off will ask the
                // password through polkit (OS-208).
                title: i18n("Face Guard"); iconName: "camera-web"
                stateText: i18n("Not available")
                enabled: false
            }
            Tile {
                title: i18n("Night light"); iconName: "redshift-status-on"
                on: !Brightness.NightLightInhibitor.inhibited
                stateText: on ? i18n("On") : i18n("Paused")
                onClicked: Brightness.NightLightInhibitor.toggleInhibition()   // a singleton of Plasma's plugin
            }
            Tile {
                title: i18n("Do Not Disturb"); iconName: "notifications-disabled"
                on: root.dndOn()
                stateText: on ? i18n("On") : i18n("Off")
                onClicked: {
                    notificationSettings.notificationsInhibitedUntil = on ? undefined : new Date(8640000000000000);
                    notificationSettings.save();
                }
            }
            Tile {
                title: i18n("Airplane"); iconName: "flightmode-on"
                on: root.beforeAirplane !== null
                stateText: on ? i18n("Radios off") : i18n("Off")
                onClicked: root.setAirplane(!on)
            }
        }
        PC3.Label {
            visible: root.tailnetNoteShown
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            opacity: 0.75
            text: i18n("Tailscale is switched outside the shell; this tile only shows whether it is connected.")
        }

        // Footer: AI Core, Shield, Access.
        RowLayout {
            Layout.fillWidth: true
            Repeater {
                model: [["ai", "cpu", i18n("AI Core")], ["shield", "security-high", i18n("Shield")], ["access", "preferences-desktop-accessibility", i18n("Access")]]
                delegate: PC3.ToolButton {
                    required property var modelData
                    Layout.fillWidth: true
                    icon.name: modelData[1]
                    text: modelData[2]
                    checkable: true
                    checked: root.panel === modelData[0]
                    onClicked: root.panel = checked ? modelData[0] : ""
                }
            }
        }

        ColumnLayout {
            visible: root.panel === "ai"
            Layout.fillWidth: true
            PC3.Label {
                text: !sessionWatcher.registered ? i18n("ZeroAI is off.")
                     : i18n("Core: %1", String(root.unwrap(zeroStatus.properties.CoreStatus, i18n("unknown"))))
            }
            RowLayout {
                PC3.Button {
                    text: i18n("Open ZeroAI")
                    enabled: sessionWatcher.registered
                    onClicked: { root.expanded = false; root.call("org.zeroos.zeroai.Session1", "/org/zeroos/zeroai/Intent", "org.zeroos.zeroai.Intent1", "Ask", [""]); }
                }
                PC3.Button {
                    text: i18n("Emergency Stop")
                    icon.name: "process-stop"
                    enabled: sessionWatcher.registered
                    onClicked: stopConfirm.visible = true
                }
            }
            RowLayout {
                id: stopConfirm
                visible: false
                PC3.Label { text: i18n("Stop every task?"); Layout.fillWidth: true }
                // One confirmation, never a password (SR-33); the overlay holds the stop (OS-241).
                PC3.Button {
                    text: i18n("Stop")
                    onClicked: {
                        stopConfirm.visible = false;
                        root.expanded = false;
                        root.call("org.zeroos.zeroai.Session1", "/org/zeroos/zeroai/Intent", "org.zeroos.zeroai.Intent1", "Ask", [""]);
                    }
                }
                PC3.Button { text: i18n("Cancel"); onClicked: stopConfirm.visible = false }
            }
        }

        ColumnLayout {
            visible: root.panel === "shield"
            Layout.fillWidth: true
            Repeater {
                model: [["status", i18n("Overall")], ["selinux", i18n("SELinux")], ["firewall_default_zone", i18n("Firewall zone")],
                        ["failed_units", i18n("Failed services")], ["update_staged", i18n("Update staged")]]
                delegate: RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    PC3.Label { text: modelData[1]; opacity: 0.7; Layout.fillWidth: true }
                    PC3.Label { text: root.healthValue(modelData[0]) }
                }
            }
            PC3.Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                opacity: 0.6
                font: Kirigami.Theme.smallFont
                text: Health.available ? i18n("From zeroos-health, %1 s ago. Egress and camera figures arrive with ZeroAI's audit log.", Health.age)
                                       : i18n("No health report yet: every figure is unknown.")
            }
        }

        RowLayout {
            visible: root.panel === "access"
            Layout.fillWidth: true
            // Plasma's own settings pages: a plasmoid cannot write these settings (OS-240).
            PC3.Button { text: i18n("Large text"); Layout.fillWidth: true; onClicked: { root.expanded = false; KCMUtils.KCMLauncher.openSystemSettings("kcm_fonts"); } }
            PC3.Button { text: i18n("High contrast"); Layout.fillWidth: true; onClicked: { root.expanded = false; KCMUtils.KCMLauncher.openSystemSettings("kcm_colors"); } }
            PC3.Button { text: i18n("Reduce motion"); Layout.fillWidth: true; onClicked: { root.expanded = false; KCMUtils.KCMLauncher.openSystemSettings("kcm_workspace"); } }
        }
    }

    /** The brightness control, for the slider delegates. */
    readonly property alias brightnessControl: brightness
}
