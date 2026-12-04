// ZeroOS layout engine (zeroos-layouts.md version 2, OS-38, OS-142, OS-227). Native KWin script;
// it never takes control away:
//  - patterns (Split, Grid, Overlap, Master-Stack, Focus) arrange the current Space once, on
//    request, with a 6 px gap; Master-Stack's ratio is read per Space when it runs;
//  - presets choose what happens to new windows: Traditional (nothing), Organized (re-grid the
//    Space when a window opens or closes), Connected (new windows join the Space's group);
//  - a group's windows raise and minimise together; any window can be moved or resized freely.
"use strict";

/** Gap between windows and at the work-area edge, in pixels (version 2, OS-227). */
const GAP = 6;
/** Master-Stack's main-window share for a Space without a configured ratio (65/35). */
const DEFAULT_RATIO = 0.65;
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

/**
 * The main window's share of the width for Master-Stack on a Space, read when the pattern runs.
 * Ratios live in the script's own configuration, `[Script-org.zeroos.layouts]` in kwinrc, one key
 * per Space id: `MasterRatio_<desktop UUID>=0.68`. The image ships Development 0.68 and Research
 * 0.58 in /etc/xdg/kwinrc; the owner may override them in ~/.config/kwinrc. Values outside
 * 0.2 to 0.8, or not numbers, fall back to 0.65.
 * @param {KWin.VirtualDesktop} desktop the Space
 * @returns {number} share between 0.2 and 0.8
 */
function ratioFor(desktop) {
    const value = Number(readConfig("MasterRatio_" + desktop.id, DEFAULT_RATIO));
    return (value >= 0.2 && value <= 0.8) ? value : DEFAULT_RATIO;
}

/**
 * Master-Stack (OS-142): the topmost window on the left at the Space's ratio, the others stacked
 * top to bottom in the rest; one window alone takes the whole area.
 */
function masterStack() {
    const ws = windowsHere();
    if (ws.length === 0) { return; }
    const a = area(), r = ratioFor(workspace.currentDesktop);
    if (ws.length === 1) {
        place(ws[0], a.x + GAP, a.y + GAP, a.width - 2 * GAP, a.height - 2 * GAP);
        log("master-stack 1 ratio " + r);
        return;
    }
    const inner = a.width - 3 * GAP, mainW = Math.round(inner * r), stackW = inner - mainW;
    const rest = ws.slice(1), h = (a.height - (rest.length + 1) * GAP) / rest.length;
    place(ws[0], a.x + GAP, a.y + GAP, mainW, a.height - 2 * GAP);
    rest.forEach((w, i) => place(w, a.x + 2 * GAP + mainW, a.y + GAP + i * (h + GAP), stackW, h));
    log("master-stack " + ws.length + " ratio " + r);
}

/** Focus (OS-142): the active window, or the topmost one, centred at 75 % of the area. */
function focus() {
    const ws = windowsHere();
    if (ws.length === 0) { return; }
    const w = ws.includes(workspace.activeWindow) ? workspace.activeWindow : ws[0];
    const a = area(), width = a.width * 0.75, height = a.height * 0.75;
    place(w, a.x + (a.width - width) / 2, a.y + (a.height - height) / 2, width, height);
    workspace.activeWindow = w;
    log("focus " + w.resourceClass);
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
    // From the layout engine's popup the active window may still be the popup itself, which is not
    // a normal window: use the topmost window of the Space then (OS-259).
    if (!w || !w.normalWindow) { w = windowsHere()[0]; }
    if (!w) { log("group: no window"); return; }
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
registerShortcut("ZeroOS Master-Stack", "ZeroOS: main window beside a stack of the others", "Meta+Alt+M", masterStack);
registerShortcut("ZeroOS Focus", "ZeroOS: centre the active window at 75 %", "Meta+Alt+F", focus);
registerShortcut("ZeroOS Toggle Group", "ZeroOS: add or remove the active window from the Space's group", "Meta+Alt+C", () => toggleGroup());
registerShortcut("ZeroOS Preset Traditional", "ZeroOS: Traditional layout preset", "", () => setPreset("traditional"));
registerShortcut("ZeroOS Preset Organized", "ZeroOS: Organized layout preset", "", () => setPreset("organized"));
registerShortcut("ZeroOS Preset Connected", "ZeroOS: Connected layout preset", "", () => setPreset("connected"));
log("loaded");
