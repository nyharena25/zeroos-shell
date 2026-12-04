// ZeroOS panel layout (docs/os/05, OS-38): ambient status bar on top, navigation spine on the
// left, dock at the bottom. Panel thicknesses from zeroos-theme version 2 (OS-223): status bar
// 36 px, spine 46 px collapsed, dock 48 px. Applied by `plasma-apply-lookandfeel --resetLayout -a org.zeroos.desktop`.

var desktopsArray = desktopsForActivity(currentActivity());
for (var j = 0; j < desktopsArray.length; j++) {
    desktopsArray[j].wallpaperPlugin = "org.kde.image";
    // The Space desktops (zeroos-spacedesk.md version 3, OS-232, OS-252, OS-255) on the first
    // display: the whole area between the status bar, the spine and the dock, since Home's widgets
    // and Zero's stage use all of it.
    if (desktopsArray[j].screen === 0) {
        var g = screenGeometry(0);
        desktopsArray[j].addWidget("org.zeroos.spacedesk", 60, 44, g.width - 68, g.height - 44 - 64);
    }
}

// Ambient status bar on every display (owner, 2026-11-22: the spine and dock stay on the first).
// Three zones (zeroos-status-bar.md version 2, section 17.1, OS-224): left, the ZeroOS button,
// the ZeroAI pill, the Spaces and the layout preset; centre, the Today hub (clock and bell);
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
    if (screenIndex === 0) {
        // The Workspaces overview takes no room; it holds Meta+O (zeroos-overview.md, OS-231).
        var overview = bar.addWidget("org.zeroos.overview");
        overview.globalShortcut = "Meta+O";
    }
    bar.addWidget("org.zeroos.layoutengine");
    bar.addWidget("org.kde.plasma.panelspacer");
    // The Today hub is the clock and the bell (zeroos-today.md, OS-229; V-SH65 second option).
    bar.addWidget("org.zeroos.today");
    bar.addWidget("org.kde.plasma.panelspacer");
    bar.addWidget("org.zeroos.resources");
    var themes = bar.addWidget("org.zeroos.themeswitch");
    if (screenIndex === 0) {
        themes.globalShortcut = "Meta+T";   // OS-199; one instance holds the shortcut
        // The Control Center (zeroos-control-center.md, OS-244) holds network, audio, battery,
        // Bluetooth and brightness; the tray keeps the other applications' icons and hides its
        // own copies of those items and of the bell (Plasma's own setting).
        bar.addWidget("org.zeroos.controlcenter");
        var tray = bar.addWidget("org.kde.plasma.systemtray");
        tray.currentConfigGroup = ["General"];
        tray.writeConfig("hiddenItems", ["org.kde.plasma.notifications", "org.kde.plasma.networkmanagement",
            "org.kde.plasma.volume", "org.kde.plasma.battery", "org.kde.plasma.bluetooth",
            "org.kde.plasma.brightness"].join(","));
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

// Bottom-left Today hub pill (owner's design section 6, OS-254): created first so
// panels().filter(p => p.location == "bottom")[0] finds it and its popup opens directly above it.
var dockTodayPanel = new Panel;
dockTodayPanel.location = "bottom";
dockTodayPanel.height = 48;
dockTodayPanel.lengthMode = "fit";
dockTodayPanel.alignment = "left";
dockTodayPanel.floating = true;
dockTodayPanel.hiding = "dodgewindows";
var dockToday = dockTodayPanel.addWidget("org.zeroos.today");
dockToday.globalShortcut = "Meta+W";

// Bottom-center Dock: per-Space pinned apps, open windows and Ask ZeroAI (OS-228).
var dock = new Panel;
dock.location = "bottom";
dock.height = 48;
dock.lengthMode = "fit";
dock.alignment = "center";
dock.floating = true;
dock.hiding = "dodgewindows";
dock.addWidget("org.zeroos.dock");
