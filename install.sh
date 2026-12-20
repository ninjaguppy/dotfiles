#!/usr/bin/env bash
# install.sh: stow this host's packages into $HOME.
#
# Anything already at a target that is not this repo's symlink is moved to
# ~/.dotfiles-backup/<timestamp>/ first, so stow can make one folded symlink
# per config directory. Safe to re-run: stowed packages are re-stowed (-R) to
# pick up new files. With -u it instead snapshots this machine into the repo
# (package list, lucastex.sty) and reports packages that came unstowed; edits
# to stowed configs need no copying, since they are symlinks into the repo.
# Also points git at hooks/ (a pre-commit secret/IP check; the repo is public).
# Written for bash 3.2 (macOS /bin/bash) and Linux.
set -euo pipefail

DOTFILES="${DOTFILES:-$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)}"
TARGET="$HOME"
BACKUP_DIR="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
LUCASTEX="$HOME/Library/CloudStorage/Dropbox/math/Automation/style/lucastex.sty"

# Directories shared by many programs. Stow never folds these into a symlink;
# the first path below them is the "fold point" that gets linked.
SHARED=(.config .local .local/bin .local/share .config/systemd .config/systemd/user
        Library "Library/Application Support")

usage() {
  cat <<EOF
Usage: install.sh [-n] [-p] [-l] [-u] [package ...]

Stow this host's packages (or only the ones named) into \$HOME.

  -n   dry run: print what would happen, change nothing
  -p   also install system packages from packages/ (brew bundle / pacman)
  -l   list this host's packages and exit
  -u   update the repo from this machine instead of stowing: refresh
       packages/ (Brewfile / pacman lists), copy lucastex.sty from Dropbox,
       warn about packages that are no longer fully stowed. Then commit
       with git or lazygit as usual.
  -h   this help
EOF
}

# --- hosts ------------------------------------------------------------------

host_name() {
  case "$(hostname -s)" in
    Mac)          echo honeycrisp ;;
    MilkBook-Pro) echo milkbook ;;
    crunchy-pear) echo crunchy-pear ;;
    *) echo "install.sh: unknown host '$(hostname -s)'; add it to host_name()" >&2; return 1 ;;
  esac
}

host_packages() {
  case "$1" in
    honeycrisp)
      echo aerospace karabiner lazygit sioyek tridactyl wezterm zshrc
      # Legacy, still stowed; drop once decided: alacritty sketchybar skhd
      echo alacritty sketchybar skhd
      ;;
    crunchy-pear)
      echo lazygit sioyek tridactyl wezterm
      # Planned: tmux, hypr, systemd-user, bin, zshrc (after the fish switch)
      ;;
    milkbook)
      # Minimal; not set up yet.
      ;;
  esac
}

# --- helpers ----------------------------------------------------------------

DRY_RUN=0
say()  { printf '%s\n' "$*"; }
warn() { printf 'warning: %s\n' "$*" >&2; }
die()  { printf 'error: %s\n' "$*" >&2; exit 1; }
run()  { if [ "$DRY_RUN" = 1 ]; then say "  would run: $*"; else "$@"; fi; }

is_shared() {
  local s
  for s in "${SHARED[@]}"; do [ "$s" = "$1" ] && return 0; done
  return 1
}

is_ignored() {
  case "${1##*/}" in .DS_Store|.git|.gitignore|README*|*~|.*.un~|.*.swp) return 0 ;; esac
  return 1
}

# Print each fold point of a package, relative to the package root, one per line.
fold_points() {
  local pkgdir=$1 rel=${2:-} entry name
  for entry in "$pkgdir/${rel:+$rel/}"* "$pkgdir/${rel:+$rel/}".[!.]*; do
    [ -e "$entry" ] || [ -L "$entry" ] || continue
    name=${entry#"$pkgdir/"}
    is_ignored "$name" && continue
    if [ -d "$entry" ] && [ ! -L "$entry" ] && is_shared "$name"; then
      fold_points "$pkgdir" "$name"
    else
      printf '%s\n' "$name"
    fi
  done
}

# True if $1 (in $HOME) is already a symlink resolving to $2 (in the repo).
links_to() {
  [ -L "$1" ] || return 1
  local a b
  a=$(readlink -f "$1" 2>/dev/null) || return 1
  b=$(readlink -f "$2")
  [ "$a" = "$b" ]
}

backup_target() {
  local rel=$1
  say "  back up ~/$rel -> ${BACKUP_DIR/#$HOME/~}/$rel"
  if [ "$DRY_RUN" = 0 ]; then
    mkdir -p "$BACKUP_DIR/$(dirname "$rel")"
    mv "$TARGET/$rel" "$BACKUP_DIR/$rel"
  fi
}

install_package() {
  local pkg=$1 pkgdir="$DOTFILES/$1" rel conflicts=0 missing=0
  [ -d "$pkgdir" ] || { warn "no package '$pkg' in $DOTFILES; skipping"; return; }
  say "== $pkg"
  while IFS= read -r rel; do
    if links_to "$TARGET/$rel" "$pkgdir/$rel"; then
      continue
    fi
    missing=1
    if [ -e "$TARGET/$rel" ] || [ -L "$TARGET/$rel" ]; then
      backup_target "$rel"; conflicts=1
    fi
  done < <(fold_points "$pkgdir")

  if [ "$DRY_RUN" = 1 ] && [ "$missing" = 0 ]; then
    say "  already stowed"
  elif [ "$DRY_RUN" = 1 ]; then
    # Stow's own dry run sees the pre-backup state, so only trust it with no conflicts.
    if [ "$conflicts" = 0 ]; then
      stow -n -v -d "$DOTFILES" -t "$TARGET" -R "$pkg" 2>&1 | grep -v 'simulation mode' | sed 's/^/  /' || true
    else
      say "  would run: stow -R $pkg"
    fi
  else
    stow -d "$DOTFILES" -t "$TARGET" -R "$pkg"
  fi
}

install_system_packages() {
  local host=$1 f
  case "$(uname -s)" in
    Darwin)
      f="$DOTFILES/packages/Brewfile.$host"
      [ -f "$f" ] || { warn "no $f; skipping system packages"; return; }
      command -v brew >/dev/null || die "Homebrew is not installed"
      run brew bundle --file="$f"
      ;;
    Linux)
      f="$DOTFILES/packages/pacman.$host.txt"
      [ -f "$f" ] || { warn "no $f; skipping system packages"; return; }
      if [ "$DRY_RUN" = 1 ]; then
        say "  would run: sudo pacman -S --needed - < $f"
      else
        sudo pacman -S --needed - < "$f"
      fi
      [ -f "$DOTFILES/packages/aur.$host.txt" ] &&
        say "AUR packages are listed in packages/aur.$host.txt; install those with your AUR helper."
      ;;
  esac
}

# --- update (-u) ------------------------------------------------------------

refresh_package_list() {
  local host=$1
  mkdir -p "$DOTFILES/packages"
  case "$(uname -s)" in
    Darwin)
      command -v brew >/dev/null || { warn "no Homebrew; skipping Brewfile"; return; }
      say "== packages/Brewfile.$host"
      run env HOMEBREW_NO_AUTO_UPDATE=1 brew bundle dump --file="$DOTFILES/packages/Brewfile.$host" --force
      ;;
    Linux)
      command -v pacman >/dev/null || { warn "no pacman; skipping package list"; return; }
      say "== packages/pacman.$host.txt, aur.$host.txt"
      if [ "$DRY_RUN" = 0 ]; then
        pacman -Qqen > "$DOTFILES/packages/pacman.$host.txt"        # explicit, from repos
        pacman -Qqem > "$DOTFILES/packages/aur.$host.txt" || true   # explicit, foreign (AUR)
      fi
      ;;
  esac
}

# Warn about packages whose fold points are not links into the repo (an app
# may have replaced a symlink with a real file).
check_links() {
  local pkg rel bad
  for pkg in "$@"; do
    [ -d "$DOTFILES/$pkg" ] || continue
    bad=0
    while IFS= read -r rel; do
      links_to "$TARGET/$rel" "$DOTFILES/$pkg/$rel" || bad=1
    done < <(fold_points "$DOTFILES/$pkg")
    [ "$bad" = 0 ] || warn "$pkg is not fully stowed; run ./install.sh -n $pkg to see why"
  done
}

update_repo() {
  local host=$1; shift
  refresh_package_list "$host"
  if [ -f "$LUCASTEX" ]; then
    say "== lucastex.sty"
    run cp "$LUCASTEX" "$DOTFILES/lucastex.sty"
  fi
  command -v stow >/dev/null && check_links "$@"
  git -C "$DOTFILES" status --short
}

# --- main -------------------------------------------------------------------

main() {
  local do_system=0 list_only=0 update=0 opt host pkgs pkg
  while getopts "npluh" opt; do
    case $opt in
      n) DRY_RUN=1 ;;
      p) do_system=1 ;;
      l) list_only=1 ;;
      u) update=1 ;;
      h) usage; exit 0 ;;
      *) usage >&2; exit 2 ;;
    esac
  done
  shift $((OPTIND - 1))

  host=$(host_name)
  if [ $# -gt 0 ]; then pkgs="$*"; else pkgs=$(host_packages "$host"); fi
  pkgs=$(echo $pkgs)   # flatten newlines

  if [ "$list_only" = 1 ]; then say "$host: ${pkgs:-(none)}"; exit 0; fi

  [ "$DRY_RUN" = 1 ] && say "Dry run on $host; nothing will change."

  # Use the tracked hooks/ (pre-commit secret check) in this clone.
  if [ "$(git -C "$DOTFILES" config core.hooksPath || true)" != hooks ]; then
    say "== git hooks"
    run git -C "$DOTFILES" config core.hooksPath hooks
  fi

  if [ "$update" = 1 ]; then update_repo "$host" $pkgs; exit 0; fi
  [ "$do_system" = 1 ] && install_system_packages "$host"

  command -v stow >/dev/null || die "GNU Stow is not installed"
  [ -n "$pkgs" ] || { say "No packages for $host."; exit 0; }
  for pkg in $pkgs; do install_package "$pkg"; done

  if [ "$DRY_RUN" = 0 ] && [ -d "$BACKUP_DIR" ]; then
    say "Backups of replaced files are in ${BACKUP_DIR/#$HOME/~}"
  fi
}

main "$@"
