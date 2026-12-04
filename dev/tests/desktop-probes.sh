# shellcheck shell=bash disable=SC2154  # run by dev/smoke.sh with bash; $out is exported there
# Feasibility probes for the desktop design's shell components (ZeroOS OS-223 to OS-232):
# V-SH60 theme switching without a command, V-SH68 hiding a panel per Space, V-SH73 task
# filtering and launching from QML, V-SH88 live window thumbnails, V-SH90 per-desktop content.
# Each result line starts with "ZPROBE <test>". Run: TESTS=desktop-probes dev/smoke.sh
set -u
dir=$(mktemp -d)

# Run one QML file for a few seconds and print its ZPROBE lines.
# $1: QML file. $2: seconds to let it run. Further arguments go to the QML application.
runqml() { local f=$1 s=${2:-6} log; shift 2; log=$(mktemp); timeout "$s" /usr/lib64/qt6/bin/qml "$f" "$@" >"$log" 2>&1; grep -E "ZPROBE|failed|rror" "$log" | grep -v udisks2 | sed "s/^qml: //"; rm -f "$log"; }

# Switch to virtual desktop $1 through KWin's own shortcut.
desk() {
  dbus-send --session --type=method_call --dest=org.kde.kglobalaccel /component/kwin \
    org.kde.kglobalaccel.Component.invokeShortcut "string:Switch to Desktop $1"
  sleep 2
}

# ---- V-SH60: is there a D-Bus route to apply a global theme? ----
echo "== V-SH60"
dbus-send --session --print-reply --dest=org.kde.plasmashell /PlasmaShell \
  org.freedesktop.DBus.Introspectable.Introspect 2>&1 | grep -o 'method name="[^"]*"' | sed 's/^/ZPROBE V-SH60 plasmashell /'
dbus-send --session --print-reply --dest=org.freedesktop.DBus / org.freedesktop.DBus.ListNames 2>&1 \
  | grep -io '"[^"]*\(lookandfeel\|globaltheme\|kded6\|KGlobalSettings\)[^"]*"' | sed 's/^/ZPROBE V-SH60 busname /'
for p in /usr/lib64/qt6/qml/org/kde/private/kcms /usr/lib64/qt6/qml/org/kde/plasma/private; do
  find "$p" -maxdepth 1 -iname '*look*' 2>/dev/null | sed 's/^/ZPROBE V-SH60 qmlmodule /'
done

# ---- V-SH73 and V-SH90: task model filtered by desktop, launcher start, current desktop ----
cat >"$dir/tasks.qml" <<'QML'
import QtQuick
import org.kde.taskmanager as TaskManager
Item {
    TaskManager.VirtualDesktopInfo { id: vdi }
    TaskManager.ActivityInfo { id: ai }
    TaskManager.TasksModel {
        id: tm
        filterByVirtualDesktop: true
        virtualDesktop: vdi.currentDesktop
        activity: ai.currentActivity
        groupMode: TaskManager.TasksModel.GroupDisabled
        launcherList: ["applications:org.kde.dolphin.desktop"]
    }
    Timer {
        interval: 2000; running: true
        onTriggered: {
            let windows = 0, launcherRow = -1;
            for (let i = 0; i < tm.count; ++i) {
                const idx = tm.makeModelIndex(i);
                if (tm.data(idx, TaskManager.AbstractTasksModel.IsLauncher)) launcherRow = i;
                else if (tm.data(idx, TaskManager.AbstractTasksModel.IsWindow)) windows++;
            }
            console.log("ZPROBE V-SH90 currentDesktop=" + vdi.currentDesktop + " names=" + vdi.desktopNames.join("|"));
            console.log("ZPROBE V-SH73 windowsOnThisDesktop=" + windows + " launcherRow=" + launcherRow);
            if (Qt.application.arguments.indexOf("launch") >= 0 && launcherRow >= 0) {
                tm.requestNewInstance(tm.makeModelIndex(launcherRow));
                console.log("ZPROBE V-SH73 requestNewInstance sent");
            }
        }
    }
}
QML

# ---- V-SH88: live thumbnail of a window through PipeWire ----
cat >"$dir/thumb.qml" <<'QML'
import QtQuick
import org.kde.taskmanager as TaskManager
import org.kde.pipewire as PipeWire
Item {
    TaskManager.ActivityInfo { id: ai }
    TaskManager.TasksModel { id: tm; activity: ai.currentActivity; groupMode: TaskManager.TasksModel.GroupDisabled }
    TaskManager.ScreencastingRequest { id: req }
    PipeWire.PipeWireSourceItem { id: src; nodeId: req.nodeId; width: 200; height: 125 }
    Timer {
        interval: 1500; running: true
        onTriggered: {
            if (tm.count > 0) {
                const ids = tm.data(tm.makeModelIndex(0), TaskManager.AbstractTasksModel.WinIdList);
                req.uuid = ids && ids.length ? ids[0] : "";
                console.log("ZPROBE V-SH88 window uuid=" + req.uuid);
            } else console.log("ZPROBE V-SH88 no window to thumbnail");
        }
    }
    Timer { interval: 5000; running: true; onTriggered: console.log("ZPROBE V-SH88 nodeId=" + req.nodeId + " ready=" + src.ready) }
}
QML

echo "== V-SH73 / V-SH90"
konsole >/dev/null 2>&1 &
sleep 4
desk 1; runqml "$dir/tasks.qml" 5 | sed 's/$/ (desktop 1, konsole open)/'
desk 2; runqml "$dir/tasks.qml" 5 | sed 's/$/ (desktop 2)/'
desk 5; runqml "$dir/tasks.qml" 5 | sed 's/$/ (desktop 5)/'
before=$(pgrep -c -x dolphin || true)
desk 1; runqml "$dir/tasks.qml" 16 -- launch &
launcher=$!
sleep 9
after=$(pgrep -c -x dolphin || true)
ps -eo pid,ppid,comm | grep -E "dolphin|kioworker|qml" | sed "s/^/ZPROBE V-SH73 ps /"
wait "$launcher"   # only the probe: Konsole and Dolphin keep running until pkill below
echo "ZPROBE V-SH73 dolphin processes before=$before after=$after"
for pid in $(pgrep -x dolphin); do echo "ZPROBE V-SH73 dolphin parent=$(ps -o comm= -p "$(ps -o ppid= -p "$pid" | tr -d ' ')")"; done

echo "== V-SH88"
if pgrep -x pipewire >/dev/null; then echo "ZPROBE V-SH88 pipewire running"; else echo "ZPROBE V-SH88 pipewire NOT running"; fi
runqml "$dir/thumb.qml" 7

# ---- V-SH68: hide the left (spine) panel per desktop through plasmashell's scripting route ----
echo "== V-SH68"
# Evaluate one Plasma desktop script and print its output.
# $1: script text.
script() {
  dbus-send --session --print-reply --dest=org.kde.plasmashell /PlasmaShell \
    org.kde.PlasmaShell.evaluateScript "string:$1" 2>&1 | grep -v '^method return' | sed 's/^/ZPROBE V-SH68 /'
}
script 'panels().forEach(function(p){print("panel location="+p.location+" hiding="+p.hiding+" height="+p.height)})'
desk 4
script 'panels().forEach(function(p){if(p.location=="left"){p.hiding="autohide"}}); panels().forEach(function(p){print("after location="+p.location+" hiding="+p.hiding)})'
sleep 3
spectacle --background --nonotify --fullscreen --output "$out/probe-desktop4-autohide.png" >/dev/null 2>&1 || true
script 'panels().forEach(function(p){if(p.location=="left"){p.hiding="none"}}); print("restored")'
desk 1
sleep 2
spectacle --background --nonotify --fullscreen --output "$out/probe-desktop1-shown.png" >/dev/null 2>&1 || true

pkill -x dolphin 2>/dev/null; pkill -x konsole 2>/dev/null
rm -rf -- "$dir"
echo "== done"
