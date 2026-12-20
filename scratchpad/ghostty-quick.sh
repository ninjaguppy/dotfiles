#!/usr/bin/env bash
# Hyper+T (aerospace.toml): toggle Ghostty's quick terminal, a floating,
# centred scratchpad (size and position in ghostty/.config/ghostty/config).
# It's a panel AeroSpace doesn't manage, so it never takes over or hides a
# normal Ghostty window, and it hides itself when focus moves elsewhere.
#
# AppleScript can only run the action "on" a terminal. Once the quick
# terminal has been opened it is one, even with no other windows. Before that
# (Ghostty just started, or no windows) a throwaway window stands in.
set -euo pipefail

osascript <<'APPLESCRIPT'
tell application "Ghostty"
    -- `launch` starts Ghostty without its initial window, so a fresh start
    -- and "running with no windows" are the same case here.
    if not running then launch
    set tmp to missing value
    if (count terminals) is 0 then set tmp to new window
    perform action "toggle_quick_terminal" on terminal 1
    if tmp is not missing value then close window tmp
end tell
APPLESCRIPT
