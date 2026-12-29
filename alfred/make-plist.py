#!/opt/homebrew/bin/python3
"""Writes palette/info.plist (run after editing this file)."""
import plistlib, os
HK, SF, RUN = "A1F0D7E1-0000-4000-8000-000000000001", "A1F0D7E1-0000-4000-8000-000000000002", "A1F0D7E1-0000-4000-8000-000000000003"
conn = lambda dst: [{"destinationuid": dst, "modifiers": 0, "modifiersubtext": "", "vitoclose": False}]
plist = {
    "bundleid": "dotfiles.palette",
    "name": "Hotkeys & command palette",
    "createdby": "dotfiles",
    "description": "All system hotkeys (AeroSpace, skhd, Hammerspoon, Karabiner, Keyboard Maestro) and palette commands",
    "readme": "Source: ~/dotfiles/alfred (palette.py). Enter runs an item; ⌘Enter opens its config at that line.",
    "webaddress": "", "category": "Tools", "disabled": False, "version": "1",
    "objects": [
        # Opened by AeroSpace's Hyper+/ (aerospace.toml) through this external
        # trigger: Alfred ignores a hotkey written into info.plist by hand.
        {"uid": HK, "type": "alfred.workflow.trigger.external", "version": 1, "config": {
            "triggerid": "palette", "availableviaurlhandler": False}},
        {"uid": SF, "type": "alfred.workflow.input.scriptfilter", "version": 3, "config": {
            "keyword": "keys", "withspace": True, "argumenttype": 1, "argumenttrimmode": 0,
            "argumenttreatemptyqueryasnil": True,
            "title": "Hotkeys & command palette", "subtext": "Search every hotkey and command",
            "runningsubtext": "Reading configs…",
            "script": "./palette.py list", "scriptfile": "", "scriptargtype": 1, "type": 0,
            "escaping": 102, "queuemode": 1, "queuedelaymode": 0, "queuedelaycustom": 3,
            "queuedelayimmediatelyinitially": True,
            "alfredfiltersresults": True, "alfredfiltersresultsmatchmode": 0}},
        {"uid": RUN, "type": "alfred.workflow.action.script", "version": 2, "config": {
            "script": "./palette.py run \"$1\"", "scriptfile": "", "scriptargtype": 1, "type": 0,
            "escaping": 102, "concurrently": False}},
    ],
    "connections": {HK: conn(SF), SF: conn(RUN)},
    "uidata": {HK: {"xpos": 30, "ypos": 30}, SF: {"xpos": 230, "ypos": 30}, RUN: {"xpos": 430, "ypos": 30}},
}
with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "palette", "info.plist"), "wb") as f:
    plistlib.dump(plist, f)
