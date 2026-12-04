// ZeroOS panel layout (docs/os/05, OS-38): ambient status bar on top, navigation spine on the
// left, dock at the bottom. Panel thicknesses from zeroos-theme version 2 (OS-223): status bar
// 36 px, spine 46 px collapsed, dock 48 px. Applied by `plasma-apply-lookandfeel --resetLayout -a org.zeroos.desktop`.

var desktopsArray = desktopsForActivity(currentActivity());
for (var j = 0; j < desktopsArray.length; j++) {
    desktopsArray[j].wallpaperPlugin = "org.kde.image";
}

// Ambient status bar on every display (owner, 2026-11-22: the spine and dock stay on the first).
// Only the first display's bar holds the system tray, so tray icons are not duplicated.
function addStatusBar(screenIndex) {
    var bar = new Panel;
    bar.screen = screenIndex;
    bar.location = "top";
    bar.height = 36;   // zeroos-theme section 17.1 (V-SH62)
    bar.floating = true;
    var launcher = bar.addWidget("org.kde.plasma.kickoff");
    launcher.currentConfigGroup = ["General"];
    launcher.writeConfig("icon", "zeroos-logo");
    bar.addWidget("org.zeroos.zeroai");
    bar.addWidget("org.kde.plasma.panelspacer");
    bar.addWidget("org.zeroos.spaces");
    bar.addWidget("org.zeroos.resources");
    bar.addWidget("org.kde.plasma.panelspacer");
    bar.addWidget("org.zeroos.layoutengine");
    if (screenIndex === 0) {
        bar.addWidget("org.kde.plasma.systemtray");
    }
    bar.addWidget("org.kde.plasma.digitalclock");
}
for (var s = 0; s < screenCount; s++) {
    addStatusBar(s);
}

// Navigation spine
var spine = new Panel;
spine.location = "left";
spine.height = 46; // collapsed width; expanded 210 px is the spine's own popup
spine.lengthMode = "fit";
spine.alignment = "center";
spine.floating = true;
spine.addWidget("org.zeroos.spine");

// Dock
var dock = new Panel;
dock.location = "bottom";
dock.height = 48;
dock.lengthMode = "fit";
dock.alignment = "center";
dock.floating = true;
dock.hiding = "dodgewindows";
var tasks = dock.addWidget("org.kde.plasma.icontasks");
tasks.currentConfigGroup = ["General"];
tasks.writeConfig("launchers", [
    "applications:org.kde.dolphin.desktop",
    "applications:org.kde.konsole.desktop",
    "applications:org.mozilla.firefox.desktop",
    "applications:systemsettings.desktop"
].join(","));
