#!/usr/bin/env bash
# Build ~/Applications/NvimGhostty.app from NvimGhostty.applescript and make
# it the default app for Markdown (.md): each file opens in nvim in a new
# Ghostty window. macOS only; not a stow package (the .app is built, not linked).
# Re-run after editing the AppleScript. Undo: Finder > Get Info on a .md file >
# Open with > another app > Change All.
set -euo pipefail
[[ $OSTYPE == darwin* ]] || { echo "macOS only" >&2; exit 1; }

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
app="$HOME/Applications/NvimGhostty.app"
bundle_id=local.nvim-ghostty
utis=(net.daringfireball.markdown)
lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

mkdir -p "$HOME/Applications"
rm -rf "$app"
osacompile -o "$app" "$here/NvimGhostty.applescript"

# Bundle id and the document types it claims, so Launch Services offers it.
plist="$app/Contents/Info.plist"
pb() { /usr/libexec/PlistBuddy -c "$1" "$plist"; }
pb "Set :CFBundleIdentifier $bundle_id" 2>/dev/null || pb "Add :CFBundleIdentifier string $bundle_id"
pb 'Delete :CFBundleDocumentTypes' 2>/dev/null || true   # osacompile adds a catch-all one
pb 'Add :CFBundleDocumentTypes array'
pb 'Add :CFBundleDocumentTypes:0 dict'
pb 'Add :CFBundleDocumentTypes:0:CFBundleTypeName string Markdown'
pb 'Add :CFBundleDocumentTypes:0:CFBundleTypeRole string Editor'
pb 'Add :CFBundleDocumentTypes:0:LSHandlerRank string Alternate'
pb 'Add :CFBundleDocumentTypes:0:LSItemContentTypes array'
for i in "${!utis[@]}"; do
  pb "Add :CFBundleDocumentTypes:0:LSItemContentTypes:$i string ${utis[$i]}"
done

codesign --force -s - "$app" 2>/dev/null   # re-sign after editing Info.plist
"$lsregister" -f "$app"

# Set the default handler (no duti needed): a few lines of Swift.
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
cat > "$tmp/setdefault.swift" <<'SWIFT'
import CoreServices
import Foundation
let args = CommandLine.arguments
for uti in args.dropFirst(2) {
  let r = LSSetDefaultRoleHandlerForContentType(uti as CFString, .all, args[1] as CFString)
  print(r == 0 ? "default for \(uti): \(args[1])" : "failed for \(uti): \(r)")
}
SWIFT
swift "$tmp/setdefault.swift" "$bundle_id" "${utis[@]}" 2> >(grep -v deprecated >&2)
