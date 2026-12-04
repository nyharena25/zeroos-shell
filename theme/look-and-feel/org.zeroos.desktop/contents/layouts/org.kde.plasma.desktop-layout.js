// ZeroOS panel layout (docs/os/05, OS-38): ambient status bar on top, navigation spine on the
// left, dock at the bottom. Panel thicknesses from zeroos-theme version 2 (OS-223): status bar
// 36 px, spine 46 px collapsed, dock 48 px. Applied by `plasma-apply-lookandfeel --resetLayout -a org.zeroos.desktop`.

var desktopsArray = desktopsForActivity(currentActivity());
for (var j = 0; j < desktopsArray.length; j++) {
    desktopsArray[j].wallpaperPlugin = "org.kde.image";
}

// Ambient status bar on every display (owner, 2026-11-22: the spine and dock stay on the first).
// Three zones (zeroos-status-bar.md version 2, section 17.1, OS-224): left, the ZeroOS button,
// the ZeroAI pill, the Spaces and the layout preset; centre, the clock and the notification bell;
// right, the resource chips, the theme switcher and, on the first display only, the system tray,
// so tray icons are not duplicated. The two flexible spacers keep the centre group in the middle.
function addStatusBar(screenIndex) {
    var bar = new Panel;
    bar.screen = screenIndex;
    bar.location = "top";
    bar.height = 36;   // zeroos-theme section 17.1 (V-SH62)
    bar.floating = true;
    var brand = bar.addWidget("org.zeroos.spaces");
    brand.currentConfigGroup = ["General"];
    brand.writeConfig("role", "brand");
    bar.addWidget("org.zeroos.zeroai");
    bar.addWidget("org.zeroos.spaces");
    bar.addWidget("org.zeroos.layoutengine");
    bar.addWidget("org.kde.plasma.panelspacer");
    bar.addWidget("org.kde.plasma.digitalclock");
    bar.addWidget("org.kde.plasma.notifications");
    bar.addWidget("org.kde.plasma.panelspacer");
    bar.addWidget("org.zeroos.resources");
    var themes = bar.addWidget("org.zeroos.themeswitch");
    if (screenIndex === 0) {
        themes.globalShortcut = "Meta+T";   // OS-199; one instance holds the shortcut
        var tray = bar.addWidget("org.kde.plasma.systemtray");
        // The bell is in the centre group; keep it out of the tray (Plasma's own setting).
        tray.currentConfigGroup = ["General"];
        tray.writeConfig("hiddenItems", "org.kde.plasma.notifications");
    }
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
var spineWidget = spine.addWidget("org.zeroos.spine");
spineWidget.globalShortcut = "Meta+S";   // expand or collapse (OS-199, zeroos-spine version 3)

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
