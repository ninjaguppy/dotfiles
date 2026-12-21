#!/usr/bin/osascript -l JavaScript
// Drop a tiled window next to another one in AeroSpace's tree, the way
// Hyprland's SUPER+drag does: drop-window.js <dragged-id> <target-id> <side>
// side = left|right|up|down: which edge of the target the dragged window ends
// up on. Along the target's container that is a plain reorder; across it, the
// target's slot becomes a new container holding both, so with {1}{2,3},
// dropping 2 on the bottom of 1 gives {1,2}{3}.
//
// AeroSpace has no "put window X next to window Y" command. But a floating
// window that is tiled again lands right after the most recently focused
// window, so this floats the window (if it isn't already), focuses the target
// then it, and runs a binding of the hidden `drop` mode in aerospace.toml that
// tiles it and swaps or joins it onto the wanted side, as one layout pass so
// nothing flashes in between. A fallback walks it there with
// `move`, whose rules (AeroSpace's MoveCommand.swift) are: along the parent's
// axis it swaps with a window sibling and enters a container sibling, going in
// after that container's most recent child (or at index 0 of a sub-container
// on the move's axis); across the parent's axis it leaves the container.
// Called by Hammerspoon (hammerspoon/.hammerspoon/init.lua) on Cmd+drag.

ObjC.import('CoreGraphics');
const app = Application.currentApplication();
app.includeStandardAdditions = true;
const AS = '/opt/homebrew/bin/aerospace';
const GAP = 10;        // inner gaps in aerospace.toml
const TOL = 6;         // points of slack in frame comparisons

let LOG = null; // optional 4th argument: a file to append a trace to
function log(msg) {
    if (!LOG) return;
    const t = new Date().toISOString().slice(11, 23);
    try { app.doShellScript(`printf '%s\\n' ${JSON.stringify('js ' + t + ' ' + msg).replace(/'/g, "'\\''")} >> '${LOG}'`); } catch (e) {}
}

// windowId: run with AEROSPACE_WINDOW_ID set, so a binding's commands act on it.
function sh(args, windowId) {
    let r;
    const env = windowId ? `AEROSPACE_WINDOW_ID=${windowId} ` : '';
    try { r = { ok: true, out: app.doShellScript(env + AS + ' ' + args) }; }
    catch (e) { r = { ok: false, out: String(e) }; }
    log(`aerospace ${args.split('|')[0].slice(0, 120)} -> ${r.ok ? 'ok' : 'FAIL ' + r.out.slice(0, 120)}`);
    return r;
}

function windows() {
    const out = {};
    for (const line of sh("list-windows --all --format '%{window-id}|%{window-layout}|%{workspace}'").out.split(/[\r\n]+/)) {
        const [id, layout, ws] = line.split('|');
        if (id) out[id] = { layout, ws };
    }
    return out;
}

function frames() {
    const list = ObjC.deepUnwrap(ObjC.castRefToObject(
        $.CGWindowListCopyWindowInfo($.kCGWindowListOptionOnScreenOnly, $.kCGNullWindowID)));
    const out = {};
    for (const w of list) {
        const b = w.kCGWindowBounds;
        if (w.kCGWindowLayer === 0 && b) out[w.kCGWindowNumber] = { x: b.X, y: b.Y, w: b.Width, h: b.Height };
    }
    return out;
}

// AeroSpace applies a layout a moment after the command returns.
function settledFrames() {
    let prev = JSON.stringify(frames());
    for (let i = 0; i < 20; i++) {
        delay(0.02);
        const cur = JSON.stringify(frames());
        if (cur === prev) break;
        prev = cur;
    }
    return JSON.parse(prev);
}

const axisOf = (layout) => layout.startsWith('h') ? 'x' : 'y';
const dirAxis = (dir) => (dir === 'left' || dir === 'right') ? 'x' : 'y';
const lo = (f, a) => a === 'x' ? f.x : f.y;
const len = (f, a) => a === 'x' ? f.w : f.h;
const hi = (f, a) => lo(f, a) + len(f, a);
const mid = (f, a) => lo(f, a) + len(f, a) / 2;
const other = (a) => a === 'x' ? 'y' : 'x';
const near = (u, v) => Math.abs(u - v) <= TOL;

// Which side of t is d on, if d is t's direct neighbour in the same container.
function siblingSide(d, t, layout, dl, tl) {
    if (dl !== tl || !dl.includes('tiles')) return null;
    const a = axisOf(dl), c = other(a);
    if (!near(lo(d, c), lo(t, c)) || !near(hi(d, c), hi(t, c))) return null;
    if (Math.abs(lo(d, a) - hi(t, a) - GAP) <= TOL + GAP) return a === 'x' ? 'right' : 'down';
    if (Math.abs(lo(t, a) - hi(d, a) - GAP) <= TOL + GAP) return a === 'x' ? 'left' : 'up';
    return null;
}

const opposite = { left: 'right', right: 'left', up: 'down', down: 'up' };

function shAll(cmds) {
    return sh(cmds.map((c) => c + ' 2>/dev/null').join(`; ${AS} `));
}

// Commands that take D, T's direct neighbour on side `at` in T's container
// (whose axis is parentAxis), to side `side` of T.
function sideCmds(D, at, side, parentAxis) {
    if (dirAxis(side) === parentAxis) {
        return at === side ? [] : [`move --window-id ${D} ${opposite[at]}`]; // swap past T
    }
    // join-with puts D first when it joins rightwards/downwards, else last.
    const cmds = [`join-with --window-id ${D} ${opposite[at]}`];
    const dFirst = at === 'left' || at === 'up';
    const wantFirst = side === 'left' || side === 'up';
    if (dFirst !== wantFirst) cmds.push(`move --window-id ${D} ${side}`);
    return cmds;
}

function run(argv) {
    const [D, T, side] = argv;
    LOG = argv[3] || null;
    log(`drop ${D} on ${side} of ${T}`);
    if (!D || !T || !opposite[side]) return 'usage: drop-window.js <dragged-id> <target-id> left|right|up|down';
    if (D === T) return 'same window';
    let info = windows();
    if (!info[D] || !info[T]) return 'unknown window';
    if (info[T].layout === 'floating') return 'target is floating';
    const ws = info[T].ws;
    // A floating window that is tiled again goes right after the most recent
    // window, in its container (MacWindow.swift, unbindAndGetBindingDataFor-
    // NewTilingWindow). Hammerspoon has floated D while dragging it.
    if (info[D].layout !== 'floating') {
        // Floating D can collapse T's container, so read T's layout after.
        sh(`layout --window-id ${D} floating`);
        info = windows();
    }
    const tl = info[T].layout;
    if (info[D].ws !== ws) sh(`move-node-to-workspace --window-id ${D} ${ws}`);
    // Focus T, so tiling D puts it right after T. The placement is one
    // [mode.drop.binding] in aerospace.toml, so AeroSpace lays out once; it
    // acts on D through AEROSPACE_WINDOW_ID, as D must not be focused: that
    // would make it, or (via macOS) another window of its app, the most recent.
    const keys = { h_tiles: { left: 'a', right: 'b', up: 'c', down: 'd' },
                   v_tiles: { left: 'e', right: 'f', up: 'g', down: 'h' } };
    for (let i = 0; i < 5; i++) {
        sh(`focus --window-id ${T}`);
        if (sh("list-windows --focused --format '%{window-id}'").out.trim() === String(T)) break;
        delay(0.03);
    }
    if (keys[tl]) sh(`trigger-binding ${keys[tl][side]} --mode drop`, D);
    else sh(`layout --window-id ${D} tiling`);
    if (tl.includes('accordion')) return 'ok';
    {
        const f = settledFrames();
        info = windows();
        if (info[D].layout === 'floating') return 'could not tile the window again';
        const got = f[D] && f[T] && siblingSide(f[D], f[T], null, info[D].layout, info[T].layout);
        log(`after binding: D ${JSON.stringify(f[D])} ${info[D].layout}, T ${JSON.stringify(f[T])} ${info[T].layout}, D is ${got} of T`);
        if (got === side) return 'ok';
        log('not placed; falling back to the move walk');
    }

    // Not where expected: walk D next to T with `move` (T is focused, so
    // "most recent child" leads to it), then put it on the right side.
    sh(`focus --window-id ${T}`);
    let at = null;
    const seen = {};
    for (let i = 0; i < 12; i++) {
        const f = settledFrames();
        info = windows();
        const d = f[D], t = f[T];
        if (!d || !t) return 'lost a window';
        at = siblingSide(d, t, null, info[D].layout, info[T].layout);
        if (at) break;
        const key = JSON.stringify([d, t]);
        if (seen[key]) return 'gave up: going in circles';
        seen[key] = true;
        // Head the way T lies: sideways if they don't overlap horizontally.
        let dir;
        if (hi(t, 'x') <= lo(d, 'x')) dir = 'left';
        else if (lo(t, 'x') >= hi(d, 'x')) dir = 'right';
        else dir = mid(t, 'y') < mid(d, 'y') ? 'up' : 'down';
        if (!sh(`move --window-id ${D} --boundaries-action fail ${dir}`).ok) return `stuck moving ${dir}`;
    }
    if (!at) return 'gave up';

    shAll([...sideCmds(D, at, side, axisOf(info[T].layout)), `focus --window-id ${D}`]);
    return 'ok';
}
