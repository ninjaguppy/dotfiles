#!/usr/bin/env bash
# Links ~/dotfiles/alfred/palette into Alfred's synced preferences as a
# workflow (Alfred follows symlinked workflow folders). macOS only.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
prefs=$(/opt/homebrew/bin/python3 -c 'import json,os;print(json.load(open(os.path.expanduser("~/Library/Application Support/Alfred/prefs.json")))["current"])')
link="$prefs/workflows/user.workflow.dotfiles-palette"
if [[ -L $link ]]; then rm "$link"
elif [[ -e $link ]]; then echo "$link exists and is not a symlink; leaving it" >&2; exit 1; fi
ln -s "$here/palette" "$link"
echo "linked $link -> $here/palette"
