// ZeroOS layout engine (docs/os/05, OS-38). Native KWin script; it never takes control away:
//  - patterns (Split, Grid, Overlap) arrange the current Space once, on request;
//  - presets choose what happens to new windows: Traditional (nothing), Organized (re-grid the
//    Space when a window opens or closes), Connected (new windows join the Space's group);
//  - a group's windows raise and minimise together; any window can be moved or resized freely.
"use strict";

const GAP = 8;
let preset = "traditional";
const groups = {};          // desktop id -> array of window internalId strings
let syncingMinimize = false;

function log(msg) { console.log("zeroos-layouts: " + msg); }

function onCurrentSpace(w) {
    return w.desktops.length === 0 || w.desktops.includes(workspace.currentDesktop);
}

function arrangeable(w, output) {
    return w.normalWindow && !w.minimized && !w.fullScreen && w.moveable && w.resizeable
        && onCurrentSpace(w) && (!output || w.output === output);
}

// Arrangeable windows on the active output, topmost first.
function windowsHere() {
    const output = workspace.activeScreen;
    return workspace.stackingOrder.filter(w => arrangeable(w, output)).reverse();
}

function area() {
    return workspace.clientArea(KWin.MaximizeArea, workspace.activeScreen, workspace.currentDesktop);
}

function place(w, x, y, width, height) {
    if (w.maximizable) { w.setMaximize(false, false); }
    w.frameGeometry = { x: Math.round(x), y: Math.round(y), width: Math.round(width), height: Math.round(height) };
}

function split() {
    const ws = windowsHere();
    if (ws.length < 2) { log("split: fewer than two windows"); return; }
    const a = area(), half = (a.width - 3 * GAP) / 2;
    place(ws[0], a.x + GAP, a.y + GAP, half, a.height - 2 * GAP);
    place(ws[1], a.x + 2 * GAP + half, a.y + GAP, half, a.height - 2 * GAP);
    log("split " + ws.length);
}

function grid(list) {
    const ws = list || windowsHere();
    if (ws.length === 0) { return; }
    const a = area();
    const cols = Math.ceil(Math.sqrt(ws.length)), rows = Math.ceil(ws.length / cols);
    const cw = (a.width - (cols + 1) * GAP) / cols, ch = (a.height - (rows + 1) * GAP) / rows;
    ws.forEach((w, i) => {
        const c = i % cols, r = Math.floor(i / cols);
        place(w, a.x + GAP + c * (cw + GAP), a.y + GAP + r * (ch + GAP), cw, ch);
    });
    log("grid " + ws.length);
}

function overlap() {
    const ws = windowsHere().reverse();   // bottom first, so the topmost stays in front
    const a = area(), step = 40;
    const width = a.width * 0.62, height = a.height * 0.68;
    ws.forEach((w, i) => place(w, a.x + 2 * GAP + i * step, a.y + 2 * GAP + i * step, width, height));
    log("overlap " + ws.length);
}

// Groups ("Connected")
function groupOf(desktop) {
    if (!groups[desktop.id]) { groups[desktop.id] = []; }
    return groups[desktop.id];
}

function membersOf(w) {
    for (const id in groups) {
        if (groups[id].includes(w.internalId.toString())) {
            return workspace.windowList().filter(o => groups[id].includes(o.internalId.toString()));
        }
    }
    return [];
}

function toggleGroup(w) {
    w = w || workspace.activeWindow;
    if (!w || !w.normalWindow) { return; }
    const g = groupOf(workspace.currentDesktop), key = w.internalId.toString(), i = g.indexOf(key);
    if (i >= 0) { g.splice(i, 1); log("ungrouped " + w.resourceClass); }
    else { g.push(key); log("grouped " + w.resourceClass + " (" + g.length + ")"); }
}

function forget(w) {
    const key = w.internalId.toString();
    for (const id in groups) {
        const i = groups[id].indexOf(key);
        if (i >= 0) { groups[id].splice(i, 1); }
    }
}

function watch(w) {
    w.minimizedChanged.connect(() => {
        if (syncingMinimize) { return; }
        const members = membersOf(w);
        if (members.length < 2) { return; }
        syncingMinimize = true;
        members.forEach(o => { if (o !== w) { o.minimized = w.minimized; } });
        syncingMinimize = false;
    });
}

workspace.windowActivated.connect(w => {
    if (!w) { return; }
    const members = membersOf(w);
    if (members.length < 2) { return; }
    members.forEach(o => { if (o !== w) { workspace.raiseWindow(o); } });
    workspace.raiseWindow(w);
});

workspace.windowAdded.connect(w => {
    watch(w);
    if (!w.normalWindow) { return; }
    if (preset === "connected" && onCurrentSpace(w)) { toggleGroup(w); }
    if (preset === "organized") { grid(); }
});

workspace.windowRemoved.connect(w => {
    forget(w);
    if (preset === "organized") { grid(); }
});

workspace.windowList().forEach(watch);

// Sets the preset only; it never moves windows by itself. The layoutengine plasmoid saves one
// preset per Space and re-sends it on every Space change (OS-126, V-SH55), and invokes
// "ZeroOS Grid" itself when the owner chooses Organized, so re-sending never re-arranges a Space.
function setPreset(name) {
    preset = name;
    log("preset " + name);
}

registerShortcut("ZeroOS Split", "ZeroOS: split the two front windows", "Meta+Alt+S", split);
registerShortcut("ZeroOS Grid", "ZeroOS: arrange the Space in a grid", "Meta+Alt+G", () => grid());
registerShortcut("ZeroOS Overlap", "ZeroOS: cascade the Space's windows", "Meta+Alt+O", overlap);
registerShortcut("ZeroOS Toggle Group", "ZeroOS: add or remove the active window from the Space's group", "Meta+Alt+C", () => toggleGroup());
registerShortcut("ZeroOS Preset Traditional", "ZeroOS: Traditional layout preset", "", () => setPreset("traditional"));
registerShortcut("ZeroOS Preset Organized", "ZeroOS: Organized layout preset", "", () => setPreset("organized"));
registerShortcut("ZeroOS Preset Connected", "ZeroOS: Connected layout preset", "", () => setPreset("connected"));
log("loaded");
