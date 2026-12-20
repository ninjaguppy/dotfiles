#!/usr/bin/env bash
# Run a shell command in a new Ghostty window (as Hyprland's
# `ghostty -e ...` binds do on crunchy-pear). AppleScript opens the window in
# the running Ghostty instead of starting a second copy with `open -na`; it
# starts Ghostty if needed. The window closes when the command exits.
#
# Usage: ghostty-run.sh 'shell command'
# The command runs in a login zsh, so Homebrew's PATH (~/.zprofile) applies:
# AeroSpace starts commands with a bare PATH.
set -euo pipefail

osascript - "$1" <<'APPLESCRIPT'
on run argv
    tell application "Ghostty"
        set cfg to new surface configuration
        set command of cfg to "/bin/zsh -lc " & quoted form of (item 1 of argv)
        new window with configuration cfg
        activate
    end tell
end run
APPLESCRIPT
