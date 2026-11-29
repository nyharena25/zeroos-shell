# shellcheck shell=bash disable=SC2154  # run by dev/smoke.sh with bash; $out is exported there
# Print which KWin scripting and D-Bus APIs this KWin build offers (used to choose the Phase 3 design).
probe=$(mktemp --suffix=.js)
cat >"$probe" <<'JS'
console.log("ZPROBE raiseWindow=" + typeof workspace.raiseWindow);
console.log("ZPROBE createDesktop=" + typeof workspace.createDesktop);
console.log("ZPROBE desktops=" + workspace.desktops.length + " names=" + workspace.desktops.map(d => d.name).join("|"));
console.log("ZPROBE clientArea=" + typeof workspace.clientArea + " MaximizeArea=" + KWin.MaximizeArea);
console.log("ZPROBE registerShortcut=" + typeof registerShortcut + " callDBus=" + typeof callDBus);
console.log("ZPROBE tilingForScreen=" + typeof workspace.tilingForScreen);
JS
id=$(dbus-send --session --print-reply --dest=org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript \
     "string:$probe" string:zeroos-probe | awk '/int32/ {print $2}')
echo "script id: $id"
dbus-send --session --print-reply --dest=org.kde.KWin "/Scripting/Script$id" org.kde.kwin.Script.run; dbus-send --session --print-reply --dest=org.kde.KWin /Scripting org.freedesktop.DBus.Introspectable.Introspect | grep -E "node name|method name"
sleep 1
dbus-send --session --print-reply --dest=org.kde.KWin /VirtualDesktopManager \
  org.freedesktop.DBus.Introspectable.Introspect | grep -E "method name|property name" 
