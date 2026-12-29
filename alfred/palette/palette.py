#!/opt/homebrew/bin/python3
"""Hotkey cheat sheet + command palette for Alfred (honeycrisp).

  palette.py list        Alfred Script Filter JSON: every hotkey from the
                         configs below, plus palette-only commands
  palette.py panel       grouped JSON for the Hammerspoon panel (Hyper+/):
                         cards of hotkeys plus a flat list for its search bar
  palette.py run <arg>   run what an item's arg names

Sources, read fresh on each open so the list never goes stale:
  AeroSpace   ~/.config/aerospace/aerospace.toml (every mode but `drop`)
  skhd        ~/.config/skhd/skhdrc (uncommented lines)
  Hammerspoon mouse bindings and Hyper+/ (fixed list below)
  Karabiner   rule descriptions of the selected profile
  KM          Keyboard Maestro macros with an active hotkey trigger

An item's arg is `<kind>:<payload>`: aero:<json list of AeroSpace commands>,
sh:<shell command>, km:<macro uid>, edit:<line>:<file>.
"""
import json
import os
import plistlib
import re
import shlex
import subprocess
import sys
import tomllib

HOME = os.path.expanduser("~")
AEROSPACE = "/opt/homebrew/bin/aerospace"
AERO_TOML = f"{HOME}/.config/aerospace/aerospace.toml"
SKHDRC = f"{HOME}/.config/skhd/skhdrc"
KARABINER = f"{HOME}/.config/karabiner/karabiner.json"
HS_INIT = f"{HOME}/.hammerspoon/init.lua"
KM_MACROS = f"{HOME}/Library/Application Support/Keyboard Maestro/Keyboard Maestro Macros.plist"
GHOSTTY_RUN = f"{HOME}/.config/aerospace/ghostty-run.sh"
PATH = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

ICONS = {
    "AeroSpace": "/Applications/AeroSpace.app",
    "skhd": "/System/Applications/Utilities/Terminal.app",
    "Hammerspoon": "/Applications/Hammerspoon.app",
    "Karabiner": "/Applications/Karabiner-Elements.app",
    "Keyboard Maestro": "/Applications/Keyboard Maestro.app",
    "Palette": "/System/Applications/Utilities/Terminal.app",
}

# ---------------------------------------------------------------- key names

HYPER = {"cmd", "ctrl", "alt", "shift"}
MOD_SYM = {"ctrl": "⌃", "alt": "⌥", "shift": "⇧", "cmd": "⌘"}
MOD_ORDER = ["ctrl", "alt", "shift", "cmd"]
KEY_SYM = {
    "leftsquarebracket": "[", "rightsquarebracket": "]", "slash": "/",
    "backslash": "\\", "comma": ",", "period": ".", "minus": "-",
    "equal": "=", "quote": "'", "semicolon": ";", "backtick": "`",
    "tab": "⇥", "space": "Space", "esc": "Esc", "enter": "↩",
    "return": "↩", "backspace": "⌫", "left": "←", "right": "→",
    "up": "↑", "down": "↓",
}


def key_parts(mods, key):
    """('cmd','alt'), 'm' -> ('⌥⌘', 'M'); all four modifiers -> ('Hyper', 'M')."""
    norm = set()
    for m in (m.lower() for m in mods):
        if m[:1] in "lr" and m[1:] in ("cmd", "ctrl", "alt", "shift"):
            m = m[1:]                      # skhd's lcmd/rcmd etc.
        norm.add("alt" if m in ("opt", "option") else m)
    mods = norm
    k = KEY_SYM.get(key.lower(), key.upper() if len(key) == 1 else key)
    if mods >= HYPER:
        return "Hyper", k
    return "".join(MOD_SYM[m] for m in MOD_ORDER if m in mods), k


def fmt_key(mods, key):
    m, k = key_parts(mods, key)
    return f"{m} {k}" if m == "Hyper" else m + k


def aero_parts(spec):
    parts = spec.split("-")
    return key_parts(parts[:-1], parts[-1])


def fmt_aero_key(spec):
    parts = spec.split("-")
    return fmt_key(parts[:-1], parts[-1])


MODE_TITLES = {"foo": "Window mode", "resize": "Resize mode", "spacial": "Join mode"}


def aero_group(cmds, mode):
    """Panel card for an AeroSpace binding; None keeps it out of the cards."""
    if not cmds:
        return None                       # only enters or leaves a mode: shown in the card header
    if mode != "main":
        return MODE_TITLES.get(mode, f"{mode} mode")
    v = cmds[0].split()[0]
    if "monitor" in v:
        return "Monitors"
    if v.startswith("workspace") or v == "move-node-to-workspace":
        return "Workspaces"
    if v in ("focus", "move", "join-with", "move-mouse"):
        return "Windows"
    if v == "exec-and-forget":
        return "Launchers"
    return "Layout"


# ---------------------------------------------------------------- AeroSpace

def describe_aero(cmds, comment):
    """Plain-words description of a binding's command list."""
    real = [c for c in cmds if not is_mode_noise(c)]
    if not real:
        modes = [c.split()[1] for c in cmds if c.startswith("mode ")]
        if modes and modes[0] == "main":
            return "Back to normal (main mode)"
        return f"Enter {modes[0]} mode" if modes else "(nothing)"
    if any(c.startswith("exec-and-forget") for c in real) and comment:
        return comment
    return "; then ".join(describe_one(c) for c in real)


def describe_one(c):
    w = c.split()
    v, a = w[0], w[1:]
    rest = " ".join(a)
    follow = " (and follow)" if "--focus-follows-window" in a else ""
    a = [x for x in a if not x.startswith("--")]
    arg = " ".join(a)
    if v == "focus":
        return f"Focus window {arg}"
    if v == "move":
        return f"Move window {arg}"
    if v == "join-with":
        return f"Join with the window {arg}"
    if v == "workspace":
        return {"next": "Next workspace", "prev": "Previous workspace"}.get(arg, f"Go to workspace {arg}")
    if v == "move-node-to-workspace":
        return f"Send window to workspace {arg}"
    if v == "move-node-to-monitor":
        return f"Send window to monitor {arg}{follow}"
    if v == "move-workspace-to-monitor":
        return f"Move workspace to monitor {arg}"
    if v == "focus-monitor":
        return f"Focus monitor {arg}"
    if v == "layout":
        if "floating" in a:
            return "Toggle floating / tiling"
        if "accordion" in a:
            return "Accordion layout (toggle orientation)"
        if "tiles" in a:
            return "Tiles layout (toggle orientation)"
        return f"Layout {arg}"
    if v == "resize":
        dim, amt = a[0], a[1]
        grow = amt.startswith("+")
        what = {"smart": "window", "width": "width", "height": "height"}.get(dim, dim)
        return f"{'Grow' if grow else 'Shrink'} {what} by {amt.lstrip('+-')}"
    if v == "fullscreen":
        return "Toggle fullscreen"
    if v == "workspace-back-and-forth":
        return "Previous workspace (back and forth)"
    if v == "flatten-workspace-tree":
        return "Flatten workspace tree"
    if v == "balance-sizes":
        return "Balance window sizes"
    if v == "reload-config":
        return "Reload AeroSpace config"
    if v == "move-mouse":
        return "Move mouse to window centre"
    if v == "exec-and-forget":
        m = re.match(r"open (?:-a|-b) \"?([^\"]+)\"?", rest)
        if m:
            app = m.group(1).split(".")[-1] if m.group(1).count(".") > 1 else m.group(1)
            return "Open " + re.sub(r"-setapp$", "", app)
        return "Run " + os.path.basename(rest.split()[0])
    return c


def is_mode_noise(c):
    """Commands a palette run should skip: mode changes and their border colours."""
    return c.startswith("mode ") or re.match(r"exec-and-forget (borders|sketchybar) ", c) is not None


def first_sentence(lines):
    """'Terminal strip over the break: Ghostty ...' -> 'Terminal strip over the break'."""
    text = " ".join(lines)
    return re.split(r"(?<=[^.])[.:](?:\s|$)", text, maxsplit=1)[0].strip() if text else ""


def toml_lines(path):
    """(section, key) -> (line number, comment just above the key)."""
    out, section, comment = {}, None, []
    with open(path) as f:
        for n, line in enumerate(f, 1):
            s = line.strip()
            if s.startswith("["):
                section, comment = s.strip("[]"), []
            elif s.startswith("#"):
                t = s.lstrip("#").strip()
                if t and not t.startswith("See:"):
                    comment.append(t)
            elif not s:
                comment = []
            else:
                m = re.match(r"([A-Za-z0-9-]+)\s*=", s)
                if m:
                    out[(section, m.group(1))] = (n, first_sentence(comment))
                    comment = []
    return out


def aerospace_items():
    with open(AERO_TOML, "rb") as f:
        cfg = tomllib.load(f)
    lines = toml_lines(AERO_TOML)
    modes = {name: m.get("binding", {}) for name, m in cfg.get("mode", {}).items()}

    # How each mode is reached from main, as a key prefix ("⌥Space R → ").
    prefix, queue = {"main": ""}, ["main"]
    while queue:
        cur = queue.pop(0)
        for key, cmds in modes[cur].items():
            for c in ([cmds] if isinstance(cmds, str) else cmds):
                if c.startswith("mode "):
                    target = c.split()[1]
                    if target not in prefix:
                        prefix[target] = (prefix[cur] + " " if prefix[cur] else "") + fmt_aero_key(key)
                        queue.append(target)

    items, prev = [], (None, "")
    for mode, binds in modes.items():
        if mode == "drop":   # internal: drop-window.js only
            continue
        for key, cmds in binds.items():
            cmds = [cmds] if isinstance(cmds, str) else list(cmds)
            line, comment = lines.get((f"mode.{mode}.binding", key), (1, ""))
            if not comment and cmds == prev[0]:
                comment = prev[1]      # e.g. a second key for the same launcher
            prev = (cmds, comment)
            runnable = [c for c in cmds if not is_mode_noise(c)]
            pre = prefix.get(mode)
            shown = (f"{pre} → " if pre else "") + fmt_aero_key(key)
            where = "AeroSpace" if mode == "main" else f"AeroSpace, {mode} mode"
            m, k = aero_parts(key)
            items.append(item(
                describe_aero(cmds, comment), shown, where, "AeroSpace",
                arg=("aero:" + json.dumps(runnable)) if runnable else None,
                edit=(line, AERO_TOML), cmds=runnable,
                panel={"group": aero_group(runnable, mode), "mods": m, "key": k,
                       "mode": mode, "prefix": pre or ""}))
    return items


# ---------------------------------------------------------------- skhd

def skhd_items():
    items, comment = [], []
    try:
        f = open(SKHDRC)
    except OSError:
        return items
    with f:
        for n, line in enumerate(f, 1):
            s = line.strip()
            if s.startswith("#"):
                t = s.lstrip("#").strip()
                if t and ":" not in t.split()[0]:
                    comment.append(t)
                continue
            if not s:
                comment = []
                continue
            m = re.match(r"(.+?)\s+-\s+(\S+)\s*:\s*(.+)", s)
            if not m:
                continue
            mods = [x.strip() for x in m.group(1).split("+")]
            if mods == ["hyper"]:
                mods = list(HYPER)
            cmd = m.group(3)
            desc = first_sentence(comment) or cmd[:60]
            km, kk = key_parts(mods, m.group(2))
            items.append(item(desc, fmt_key(mods, m.group(2)), "skhd", "skhd",
                              arg="sh:" + cmd, edit=(n, SKHDRC),
                              panel={"group": "Launchers", "mods": km, "key": kk}))
            comment = []
    return items


# ---------------------------------------------------------------- Hammerspoon

def hammerspoon_items():
    return [
        item("Pick a window up and drop it into the tiling tree", "⌘ left-drag", "Hammerspoon",
             "Hammerspoon", edit=(1, HS_INIT),
             extra="drops on the nearest edge of the window under the pointer; floating windows just move",
             panel={"group": "Mouse", "mods": "⌘", "key": "drag"}),
        item("Show this panel: hotkeys and command palette", "Hyper /", "Hammerspoon", "Hammerspoon",
             edit=(1, HS_INIT), panel={"group": "Launchers", "mods": "Hyper", "key": "/"}),
        item("Resize the window under the pointer", "⌘ right-drag", "Hammerspoon", "Hammerspoon",
             edit=(1, HS_INIT), panel={"group": "Mouse", "mods": "⌘", "key": "right-drag"}),
    ]


# ---------------------------------------------------------------- Karabiner

def karabiner_items():
    try:
        with open(KARABINER) as f:
            cfg = json.load(f)
    except OSError:
        return []
    items = []
    for p in cfg.get("profiles", []):
        if not p.get("selected"):
            continue
        for r in p.get("complex_modifications", {}).get("rules", []):
            if r.get("enabled", True):
                d = r.get("description", "(rule)")
                items.append(item(d, "keyboard", f"Karabiner, {p.get('name')} profile",
                                  "Karabiner", edit=(1, KARABINER),
                                  panel={"group": "Keyboard", "mods": "", "key": "", "desc": karabiner_short(d)}))
    return items


def karabiner_short(d):
    """Karabiner's long rule names, shortened for a card."""
    low = d.lower()
    if low.startswith("caps_lock to hyper"):
        return "Caps Lock: Hyper when held, Esc when tapped"
    if low.startswith("home row mods"):
        return "Home-row mods (hold A R S T / N E I O)"
    if low.startswith("toggle caps_lock"):
        return "Left ⇧ then right ⇧: Caps Lock"
    if low.startswith("gaming mouse"):
        return "Gaming mouse side buttons (Minecraft map)"
    return d


# ---------------------------------------------------------------- Keyboard Maestro

# macOS virtual key codes (ANSI positions; Karabiner's Colemak output is
# already letters, so these are the letters typed).
KEYCODES = {
    0: "a", 1: "s", 2: "d", 3: "f", 4: "h", 5: "g", 6: "z", 7: "x", 8: "c", 9: "v",
    11: "b", 12: "q", 13: "w", 14: "e", 15: "r", 16: "y", 17: "t", 18: "1", 19: "2",
    20: "3", 21: "4", 22: "6", 23: "5", 24: "equal", 25: "9", 26: "7", 27: "minus",
    28: "8", 29: "0", 30: "rightsquarebracket", 31: "o", 32: "u", 33: "leftsquarebracket",
    34: "i", 35: "p", 36: "return", 37: "l", 38: "j", 39: "quote", 40: "k", 41: "semicolon",
    42: "backslash", 43: "comma", 44: "slash", 45: "n", 46: "m", 47: "period", 48: "tab",
    49: "space", 50: "backtick", 51: "backspace", 53: "esc", 122: "F1", 120: "F2",
    99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8", 101: "F9",
    109: "F10", 103: "F11", 111: "F12", 123: "left", 124: "right", 125: "down", 126: "up",
}
KM_MODS = [(256, "cmd"), (512, "shift"), (2048, "alt"), (4096, "ctrl")]


def km_items():
    try:
        with open(KM_MACROS, "rb") as f:
            data = plistlib.load(f)
    except OSError:
        return []
    items = []
    for g in data.get("MacroGroups", []):
        if not g.get("IsActive", True):
            continue
        gname = g.get("Name", "")
        for m in g.get("Macros", []):
            name = m.get("Name", "")
            if not m.get("IsActive", True) or name in ("", "None") or name.startswith("AA - "):
                continue   # "AA - …" are KM's conflict-palette helpers
            for t in m.get("Triggers", []):
                if t.get("MacroTriggerType") != "HotKey":
                    continue
                mods = [n for bit, n in KM_MODS if t.get("Modifiers", 0) & bit]
                key = KEYCODES.get(t.get("KeyCode"), f"key{t.get('KeyCode')}")
                where = "Keyboard Maestro, " + (f"in {gname[5:]}" if gname.startswith("App: ") else gname.strip("- "))
                pm, pk = key_parts(mods, key)
                app = gname[5:] if gname.startswith("App: ") else ""
                menu = gname.startswith("- Hyper Space")
                items.append(item(name, fmt_key(mods, key), where, "Keyboard Maestro",
                                  arg="km:" + m.get("UID", ""),
                                  panel={"group": "Keyboard Maestro · in apps" if app else "Keyboard Maestro",
                                         "mods": pm, "key": pk, "app": app.replace("Omnifocus", "OmniFocus"),
                                         "menu": menu}))
    return items


# ---------------------------------------------------------------- palette-only commands

def aero_lines(*args):
    try:
        out = subprocess.run([AEROSPACE, *args], capture_output=True, text=True, timeout=2).stdout
    except (OSError, subprocess.TimeoutExpired):
        return []
    return [l for l in out.splitlines() if l.strip()]


def palette_items(bound):
    """Commands with no hotkey (or worth a click): monitors, workspaces, reloads."""
    items = []

    def add(desc, cmds, extra=""):
        if len(cmds) == 1 and cmds[0] in bound:
            return            # a hotkey already does exactly this; it is listed with its key
        items.append(item(desc, "palette", "Palette (no hotkey)", "AeroSpace",
                          arg="aero:" + json.dumps(cmds), cmds=cmds, extra=extra))

    monitors = [l.split("|", 1) for l in aero_lines("list-monitors", "--format", "%{monitor-id}|%{monitor-name}")]
    for mid, name in monitors:
        add(f"Send window to monitor: {name}", [f"move-node-to-monitor --focus-follows-window {mid}"])
        add(f"Move workspace to monitor: {name}", [f"move-workspace-to-monitor {mid}"])
        add(f"Focus monitor: {name}", [f"focus-monitor {mid}"])
    if len(monitors) > 1:
        add("Send window to the next monitor", ["move-node-to-monitor --focus-follows-window --wrap-around next"])
    for ws in aero_lines("list-workspaces", "--all"):
        add(f"Go to workspace {ws}", [f"workspace {ws}"])
        add(f"Send window to workspace {ws}", [f"move-node-to-workspace {ws}"])
    add("Balance window sizes", ["balance-sizes"])
    add("Flatten workspace tree", ["flatten-workspace-tree"])
    add("Toggle floating / tiling", ["layout floating tiling"])
    add("Toggle fullscreen", ["fullscreen"])
    add("Reload AeroSpace config", ["reload-config"])

    def sh(desc, cmd, extra=""):
        items.append(item(desc, "palette", "Palette (no hotkey)", "Palette", arg="sh:" + cmd, extra=extra))

    sh("Reload Hammerspoon", "killall Hammerspoon; sleep 0.5; open -g -a Hammerspoon")
    sh("Restart skhd", "skhd --restart-service")
    for label, path in [("aerospace.toml", AERO_TOML), ("Hammerspoon init.lua", HS_INIT),
                        ("skhdrc", SKHDRC), ("karabiner.json", KARABINER),
                        ("this palette (palette.py)", os.path.realpath(__file__))]:
        sh(f"Edit {label}", f"{shlex.quote(GHOSTTY_RUN)} {shlex.quote('nvim ' + shlex.quote(path))}")
    return items


# ---------------------------------------------------------------- Alfred items

def item(title, key, where, source, arg=None, edit=None, cmds=None, extra="", panel=None):
    sub = f"{key}   ·   {where}"
    it = {
        "uid": f"{source}|{key}|{title}",
        "title": title,
        "subtitle": sub + ("" if arg else "   ·   (reference only)"),
        "match": f"{title} {key} {where} {' '.join(cmds or [])} {extra}".replace("→", " "),
        "valid": bool(arg),
        "icon": {"type": "fileicon", "path": ICONS.get(source, ICONS["Palette"])},
        "text": {"largetype": f"{key}\n{title}" + (f"\n{extra}" if extra else ""),
                 "copy": f"{key}  {title}"},
    }
    if arg:
        it["arg"] = arg
    it["_panel"] = dict(panel or {}, title=title, where=where, arg=arg,
                        edit=f"edit:{edit[0]}:{edit[1]}" if edit else None, cmds=cmds or [])
    if edit:
        it["mods"] = {"cmd": {"valid": True, "arg": f"edit:{edit[0]}:{edit[1]}",
                              "subtitle": f"Open {os.path.basename(edit[1])} at line {edit[0]}"}}
    return it


def build():
    hot = []
    for src in (aerospace_items, skhd_items, hammerspoon_items, km_items, karabiner_items):
        try:
            hot += src()
        except Exception as e:   # one broken config must not hide the rest
            hot.append({"title": f"{src.__name__} failed: {e}", "valid": False})
    bound = set()
    for it in hot:
        if it.get("arg", "").startswith("aero:"):
            cmds = json.loads(it["arg"][5:])
            if len(cmds) == 1:
                bound.add(cmds[0])
    return hot + palette_items(bound)


def alfred():
    items = build()
    for it in items:
        it.pop("_panel", None)
    return {"items": items}


# ---------------------------------------------------------------- panel

CARD_ORDER = ["Windows", "Workspaces", "Monitors", "Layout", "Launchers", "Window mode",
              "Resize mode", "Join mode", "Mouse", "Keyboard", "Keyboard Maestro",
              "Keyboard Maestro · in apps"]


DIRS = ("left", "right", "up", "down", "prev", "next")


def merge_rows(rows):
    """Rows that differ only in a one-character key and the last word of the
    description become one row: 'Hyper M N E I  Focus window left/down/up/right',
    '⌥ 1 2 3 … T  Go to workspace'."""
    out = []
    for r in rows:
        stem, _, last = r["desc"].rpartition(" ")
        if last not in DIRS and last.lower() != r["keys"][0]["k"].lower():
            stem = ""               # only merge when the last word is the key or a direction
        for o in out:
            if (o.get("stem") == stem and stem and o["mods"] == r["mods"] and len(r["keys"][0]["k"]) == 1
                    and len(o["keys"][0]["k"]) == 1 and o["prefix"] == r["prefix"]):
                o["keys"].append(r["keys"][0])
                o["lasts"].append(last)
                break
        else:
            out.append(dict(r, stem=stem, lasts=[last]))
    for o in out:
        if len(o["keys"]) > 1:
            words = o["lasts"]
            dirs = all(w in DIRS for w in words)
            arrows = {"left": "←", "right": "→", "up": "↑", "down": "↓"}
            if dirs and all(w in arrows for w in words):
                o["desc"] = o["stem"] + " " + " ".join(arrows[w] for w in words)
            else:
                o["desc"] = o["stem"] + (" " + " / ".join(words) if dirs else "")
        o.pop("stem"), o.pop("lasts")
        o["keys"] = digit_ranges(o["keys"])
    return out


def digit_ranges(keys):
    """Keys 1 2 3 4 5 6 A C -> '1–6' A C (a range chip runs nothing; search runs one)."""
    out, run = [], []
    def flush():
        if len(run) >= 3:
            out.append({"k": f"{run[0]['k']}–{run[-1]['k']}", "arg": None})
        else:
            out.extend(run)
        run.clear()
    for k in keys:
        if k["k"].isdigit() and run and int(k["k"]) == int(run[-1]["k"]) + 1:
            run.append(k)
        else:
            flush()
            if k["k"].isdigit():
                run.append(k)
            else:
                out.append(k)
    flush()
    return out


def panel():
    items = build()
    cards, menu = {}, []
    for it in items:
        p = it.get("_panel") or {}
        g = p.get("group")
        if not g:
            continue
        if p.get("menu"):
            menu.append(p)          # KM's Hyper Space menu: one row for the lot
            continue
        row = {"mods": p.get("mods", ""), "keys": [{"k": p.get("key", ""), "arg": p.get("arg")}],
               "desc": p.get("desc") or p["title"], "prefix": p.get("prefix", ""),
               "tag": p.get("app", ""), "arg": p.get("arg"), "edit": p.get("edit")}
        cards.setdefault(g, {"title": g, "sub": "", "rows": []})["rows"].append(row)
        if p.get("prefix"):
            cards[g]["sub"] = p["prefix"] + "  ·  Space to leave"
    if menu:
        letters = " · ".join(re.sub(r"\s*\+\s*$", "", m["title"]).strip() for m in menu)
        cards.setdefault("Keyboard Maestro", {"title": "Keyboard Maestro", "sub": "", "rows": []})["rows"].insert(
            0, {"mods": "Hyper", "keys": [{"k": "Space", "arg": None}], "desc": "Launcher menu",
                "detail": letters, "prefix": "", "tag": "", "arg": None, "edit": None})
    ordered = [cards[t] for t in CARD_ORDER if t in cards] + [c for t, c in cards.items() if t not in CARD_ORDER]
    for c in ordered:
        c["rows"] = merge_rows(c["rows"])
    commands = []
    for it in items:
        p = it.get("_panel") or {}
        if not p.get("title"):
            continue
        keytxt = it.get("subtitle", "").split("   ·   ")[0]
        commands.append({"title": p["title"], "key": "" if keytxt in ("palette", "keyboard") else keytxt,
                         "where": p.get("where", ""), "arg": p.get("arg"), "edit": p.get("edit"),
                         "match": it.get("match", "")})
    return {"cards": ordered, "commands": commands}


# ---------------------------------------------------------------- run

def run(arg):
    env = dict(os.environ, PATH=PATH)
    kind, _, payload = arg.partition(":")
    if kind == "aero":
        for c in json.loads(payload):
            if c.startswith("exec-and-forget "):
                subprocess.Popen(["/bin/bash", "-c", c[len("exec-and-forget "):]], env=env,
                                 start_new_session=True)
            else:
                subprocess.run([AEROSPACE, *shlex.split(c)], env=env)
    elif kind == "sh":
        subprocess.Popen(["/bin/bash", "-c", payload], env=env, start_new_session=True)
    elif kind == "km":
        subprocess.run(["osascript", "-e",
                        f'tell application "Keyboard Maestro Engine" to do script "{payload}"'])
    elif kind == "edit":
        line, _, path = payload.partition(":")
        subprocess.Popen([GHOSTTY_RUN, f"nvim +{line} {shlex.quote(path)}"], env=env,
                         start_new_session=True)


if __name__ == "__main__":
    if len(sys.argv) >= 2 and sys.argv[1] == "run":
        run(sys.argv[2] if len(sys.argv) > 2 else "")
    elif len(sys.argv) >= 2 and sys.argv[1] == "panel":
        json.dump(panel(), sys.stdout, ensure_ascii=False)
    else:
        json.dump(alfred(), sys.stdout, ensure_ascii=False)
