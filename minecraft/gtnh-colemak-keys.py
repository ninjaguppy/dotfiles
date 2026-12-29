#!/usr/bin/env python3
"""Rebind a GTNH instance's keys for Colemak-DH (the angle-mod layout in
karabiner/.config/karabiner/karabiner.json), so Karabiner can stay on the
Colemak profile while playing and chat / NEI search type Colemak.

The rule:
  * In-world keys on the left-hand block (Q W E R T / A S D F G / Z X C V B)
    keep their physical position: forward/left/back/right become W A R S,
    inventory F, chat B, offhand swap T, Matter Manipulator cut/copy/paste/reset
    C D V X, JourneyMap waypoint Z.
  * Right-hand in-world keys (JourneyMap J, aspect menu I, GT radial menu O,
    WorldEdit L) and NEI / inventory-screen keys keep their letters
    (R recipe, U usage, A bookmark, ...), since those are picked by name.
  * NEI favorite moves from F to H: F is now the inventory key, which closes
    any inventory screen.

Each change only applies when the binding still has the expected old key, so
re-running is safe and a bind you changed by hand is left alone (reported).
Run with the game closed: Minecraft rewrites options.txt when it exits.

Usage: gtnh-colemak-keys.py [-n] [--revert] <path to .minecraft>
"""
import argparse
import datetime
import os
import shutil
import sys
from collections import defaultdict

# LWJGL 2 key codes
K = dict(Q=16, W=17, E=18, R=19, T=20, Y=21, U=22, I=23, O=24, P=25,
         A=30, S=31, D=32, F=33, G=34, H=35, J=36, K=37, L=38,
         Z=44, X=45, C=46, V=47, B=48, N=49, M=50)
NAME = {v: k for k, v in K.items()}

# binding: (old QWERTY key, new key)
CHANGES = {
    # in-world, by position
    "key.back": ("S", "R"),
    "key.right": ("D", "S"),
    "key.inventory": ("E", "F"),
    "key.chat": ("T", "B"),
    "backhand.swap_offhand": ("F", "T"),
    "salisarcana.keybind.quick_stash_focus": ("F", "T"),
    "key.journeymap.create_waypoint": ("B", "Z"),
    "key.mm-cut": ("X", "C"),
    "key.mm-copy": ("C", "D"),
    "key.mm-reset": ("Z", "X"),
    # NEI: F now closes inventory screens
    "nei.options.keys.bookmark.favorite": ("F", "H"),
    "nei.options.keys.bookmark.favorite_item": ("F", "H"),
}


def parse(line):
    """'key_<name>:<code>[:<MOD>]' -> (name, code, rest) or None."""
    if not line.startswith("key_"):
        return None
    body = line.rstrip("\n")[4:]
    parts = body.rsplit(":", 2)
    for split in (2, 1):  # with or without a modifier suffix
        if len(parts) > split:
            name = ":".join(parts[: len(parts) - split])
            try:
                code = int(parts[len(parts) - split])
            except ValueError:
                continue
            rest = parts[len(parts) - split + 1:]
            return name, code, rest
    return None


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("minecraft_dir")
    ap.add_argument("-n", "--dry-run", action="store_true")
    ap.add_argument("--revert", action="store_true", help="go back to the QWERTY binds")
    a = ap.parse_args()

    path = os.path.join(a.minecraft_dir, "options.txt")
    lines = open(path, encoding="utf-8").readlines()
    out, done, skipped = [], [], []
    seen = set()
    for line in lines:
        p = parse(line)
        if p and p[0] in CHANGES:
            name, code, rest = p
            seen.add(name)
            old, new = CHANGES[name]
            if a.revert:
                old, new = new, old
            if code == K[new]:
                pass  # already done
            elif code == K[old]:
                line = "key_%s:%d%s\n" % (name, K[new], "".join(":" + r for r in rest))
                done.append("%-45s %s -> %s" % (name, old, new))
            else:
                skipped.append("%-45s is %s, expected %s: left alone"
                               % (name, NAME.get(code, code), old))
        out.append(line)

    for n in sorted(set(CHANGES) - seen):
        skipped.append("%-45s not in options.txt" % n)

    print("\n".join(done) or "nothing to change")
    if skipped:
        print("\nskipped:\n  " + "\n  ".join(skipped))

    # letter keys bound to more than one action (most are in-world vs.
    # inventory-screen pairs, which don't clash)
    by = defaultdict(list)
    for line in out:
        p = parse(line)
        if p and p[1] in NAME and not p[2]:
            by[NAME[p[1]]].append(p[0])
    print("\nletter keys after the change:")
    for k in sorted(by):
        print("  %s  %s" % (k, ", ".join(by[k])))

    if a.dry_run or not done:
        return
    stamp = datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
    backup = path + ".bak-" + stamp
    shutil.copy2(path, backup)
    open(path, "w", encoding="utf-8").writelines(out)
    print("\nwrote %s (backup: %s)" % (path, backup))


if __name__ == "__main__":
    sys.exit(main())
