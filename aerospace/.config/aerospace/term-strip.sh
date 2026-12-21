#!/usr/bin/env bash
# Park a terminal as a narrow strip on the right edge of the workspace, over
# the break in honeycrisp's screen, so the other window gets the rest.
#
# Uses the focused window if it is Ghostty, else a Ghostty window already on
# the focused workspace, else opens a new one. Moves it to the far right of the
# workspace's tiles and sets its width.
#
# Usage: term-strip.sh [width]   (AeroSpace points, which include half the 10 pt gap:
#                                default 515 gives the 510 pt window measured 2026-12-21)
# Bound to Hyper+W in aerospace.toml; `brk` in .zshrc runs it from a shell.
set -euo pipefail
export PATH="/opt/homebrew/bin:$PATH"   # AeroSpace starts commands with a bare PATH

width=${1:-515}
app=Ghostty

ghostty_on_workspace() {
    aerospace list-windows --workspace focused --format '%{window-id} %{app-name}' |
        awk -v a="$app" '$2 == a { print $1; exit }'
}

focused=$(aerospace list-windows --focused --format '%{window-id} %{app-name}' 2>/dev/null || true)
if [[ ${focused#* } == "$app" ]]; then
    id=${focused%% *}
else
    id=$(ghostty_on_workspace)
    if [[ -z $id ]]; then
        osascript -e "if application \"$app\" is running then" \
                  -e "tell application \"$app\" to new window" \
                  -e 'end if' -e "tell application \"$app\" to activate"
        for _ in {1..30}; do
            sleep 0.1
            id=$(ghostty_on_workspace)
            [[ -n $id ]] && break
        done
        [[ -n $id ]] || { echo "term-strip: no $app window appeared" >&2; exit 1; }
    fi
fi

aerospace layout --window-id "$id" tiling 2>/dev/null || true
# Push it right until it hits the workspace edge (fail = stop there).
for _ in {1..10}; do
    aerospace move --window-id "$id" --boundaries-action fail right 2>/dev/null || break
done
aerospace resize --window-id "$id" width "$width"
