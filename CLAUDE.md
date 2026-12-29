# dotfiles: brief for Claude Code

Config files for the user's machines. Repo: `~/dotfiles`, **public** on GitHub (`ninjaguppy/dotfiles`), cloned on `honeycrisp` and `crunchy-pear`. Shared rules for all projects are in `~/code/CLAUDE.md`.

## 1. Hard rules

- **The repo is public.** Never commit secrets (SSH keys, `HA_TOKEN`, `ZOTERO_KEY`, `ZOTERO_UID`, API keys), IP addresses, or anything private. Secrets live in the macOS Keychain or an untracked `~/.zshrc.local` that `.zshrc` sources if present. Check `git diff --cached` for these before every commit.
- **`~/.ssh/config` is never tracked** (it holds host IPs).
- **Neovim is not in this repo.** It is `ninjaguppy/nvim` at `~/.config/nvim`; changes go there. (`.config/nvim` in this repo is a leftover; don't add to it.)
- **Test on one machine before rolling out** to the other, and back up any file or directory before moving or replacing it.
- Ask before guessing at anything under "Open questions".

## 2. Machines

| Name | `hostname -s` | OS / packages | Shell | Gets dotfiles |
|---|---|---|---|---|
| `honeycrisp` | `Mac` | macOS, Homebrew | zsh | yes |
| `milkbook` | `MilkBook-Pro` | macOS, Homebrew | zsh | minimal, not set up yet |
| `crunchy-pear` | `crunchy-pear` | CachyOS (Arch), Hyprland, NVIDIA; **pacman** (Shelly is the GUI on the same database; use pacman in docs and scripts) | zsh (switched from fish 2026-12-20; fish config removed, backup in `~/.dotfiles-backup/20261220-040746`) | yes |
| `ha` | n/a | Home Assistant OS, SSH as root | n/a | no |
| phone | n/a | SSH client (Blink) | n/a | no |

All on Tailscale; `honeycrisp`'s `~/.ssh/config` defines `milkbook`, `crunchy-pear`, `ha`, `milkbook-lan` (ProxyJump via crunchy-pear) and `llm` (forwards 11434 to Ollama). Daily work is local on `honeycrisp`; `crunchy-pear` is for its own config, long jobs, and the phone (tmux + Claude Code with Remote Control). Per-host logic keys on the `hostname -s` values above.

## 3. Current state vs. target

**Now (Dec 2026): mostly on GNU Stow.** One package per program, mirroring `$HOME`: `<pkg>/.config/<prog>/...` or `<pkg>/.<file>`.

- `install.sh` stows a host's packages (the `hostname -s` → package map is `host_packages()` in it). Anything already at a target that isn't the repo's symlink is moved to `~/.dotfiles-backup/<timestamp>/` first. Flags: `-n` dry run, `-l` list the host's packages, `-p` also install system packages from `packages/`, or name packages to do only those.
- `install.sh -u` goes the other way (there is no separate backup/update script; stowed edits are already in the repo): refreshes `packages/` for the host and warns about packages that are no longer fully stowed. Commit with git or lazygit afterwards.
- `hooks/pre-commit` refuses commits that add anything looking like a secret or IP address; `install.sh` enables it with `git config core.hooksPath hooks` (per clone, so run `install.sh` once on each machine). `--no-verify` bypasses it for a false positive.
- Stowed on honeycrisp: aerospace, claude, ghostty, hammerspoon, karabiner, lazygit, less, sioyek, tridactyl, wezterm, zshrc, and legacy alacritty, sketchybar, skhd. Stowed on crunchy-pear: claude (2026-12-29), ghostty, hypr, lazygit, less, sioyek, tridactyl, wezterm, zshrc.
- Not packages yet: `alfred/` (linked by its own `install.sh`, see its row), `.doom.d`, `.vimrc`, `lucastex.sty` (not stowed: it is the master copy; documents load it as `\usepackage{/Users/lucaskerbs/dotfiles/lucastex}`. Merged on 2026-12-20 with the general parts of the `paperstyle.sty` files in `~/math/projects`; the Dropbox copy under `Automation/style` is an old frozen version that 95 old homework files still load), `iterm2` (a bare plist, wrong layout for stow), `yabai` (legacy, unstowed), `scratchpad/`, `macos/` (macOS setup that is built, not linked; see the `macos/nvim-md` row below).

- Link: `stow -d ~/dotfiles -t ~ <pkg>`; unlink: `stow -d ~/dotfiles -t ~ -D <pkg>`; dry run: add `-n -v`.
- **Adopting an existing config:** back it up, then move the whole directory into the package and stow in one command, so Stow makes a single folded directory symlink and files the program creates later land in the repo:
  `cp -a ~/.config/X ~/.config/X.bak && mv ~/.config/X ~/dotfiles/X/.config/X && stow -d ~/dotfiles -t ~ X`
- Then check: `ls -ld ~/.config/X` shows a symlink into `~/dotfiles/X`.
- Add the package to `host_packages()` in `install.sh`, then commit. Migrate one package at a time.

## 4. Packages and which machine owns them

| Package | Target | Machines | Status |
|---|---|---|---|
| `claude` | `~/.claude/CLAUDE.md` only | honeycrisp, crunchy-pear, milkbook | stowed on honeycrisp 2026-12-20; the other machines get it with `git pull` + `./install.sh`. The user-level brief every Claude Code session reads (the privacy rule). `.claude` is in `SHARED` in `install.sh`, so stow links the one file and never folds or backs up `~/.claude` itself (Claude Code keeps sessions, settings and memory there). Public repo: nothing private in it |
| `aerospace` | `~/.config/aerospace` | honeycrisp | stowed. Holds the Hyper+B paper-popup binding, and Hyper+W (`term-strip.sh`; `brk` in a shell): Ghostty parked far right at 510 pt over the break in honeycrisp's screen |
| `wezterm` | `~/.config/wezterm` | honeycrisp, crunchy-pear | stowed. Replaced by Ghostty on both machines (2026-12-20); still stowed, drop once Ghostty has stuck |
| `ghostty` | `~/.config/ghostty` + `~/.local/bin/ghostty-edit` | honeycrisp, crunchy-pear | stowed on both (from 2026-12-20); the current terminal. One config for both OSes (`macos-*`/`gtk-*` keys; `super+` keybinds give Linux the Mac Cmd shortcuts, since Hyprland's `cmd_keys.lua` leaves SUPER alone in terminals). `ghostty-edit` is Tridactyl's `editorcmd`: blocks until nvim quits (on macOS via `open -n -W`, since the ghostty CLI can't open windows there) and runs nvim through `zsh -l` because Firefox's PATH lacks Homebrew. On Linux its window class is `tridactyl.editor`: Ghostty ignores a `--class` without a dot. On macOS Hyper+Enter (skhd) opens a window via AppleScript; on Linux Hyper+Return runs `$TERMINAL` from `variables.lua`. Check with `ghostty +validate-config`. On honeycrisp Ghostty has **Full Disk Access** (System Settings → Privacy & Security → Full Disk Access → +, added by hand 2026-12-20): `focusrelay` run from Neovim writes into OmniFocus's sandbox folder, which macOS otherwise refuses (`NSCocoaErrorDomain Code=513`). Quit and reopen Ghostty after granting |
| `sioyek` | `~/.config/sioyek/keys_user.config` (same path on macOS and Linux) | honeycrisp, crunchy-pear | stowed on both. **Not installed on crunchy-pear right now:** the v2.0.0 AppImage was removed (it lacks `synctex_under_ruler`, the `s` jump to nvim); the plan is AUR `sioyek-git` via Shelly after a full `pacman -Syu` (steps in "Pending: sioyek-git on crunchy-pear" below). The Mac's sioyek is a source build of the development branch. Colemak keys. On macOS sioyek 2.0 also reads `~/Library/Application Support/sioyek/keys_user.config`; leave that empty |
| `hammerspoon` | `~/.hammerspoon` (folded directory symlink) | honeycrisp | stowed 2026-12-21 (Hammerspoon from `brew install --cask hammerspoon`; needs **Accessibility** in System Settings, granted by hand; launches at login via `hs.autoLaunch`). Cmd+mouse on windows as SUPER+mouse in Hyprland: Cmd+left-drag picks a tiled window up (it floats under the pointer; the drag events are passed on as plain moves, or the pointer would not move) and drops it on the nearest edge of the window it is let go over (purple preview), splitting across if needed, via `aerospace/.config/aerospace/drop-window.js` (JXA; AeroSpace has no move-next-to-window command, but a floating window that is tiled again lands right after the most recently focused window. So the window stays floating while dragged and while it glides into its slot on release (Hammerspoon animates it; AeroSpace never animates), then the script focuses the target and runs one binding of the hidden `[mode.drop.binding]` in `aerospace.toml` with `AEROSPACE_WINDOW_ID=<dragged>` (`trigger-binding`), which tiles it and swaps or joins it: one AeroSpace session, so one layout pass and no in-between flash. Never focus the dragged window before that: macOS may then report another window of the same app as focused, and it lands next to that one. A `move` walk is the fallback. An optional 4th argument is a trace file. Testable from a shell: `drop-window.js <id> <target-id> left/right/up/down`); a floating window just moves. After a drop the split goes back to the sizes last seen for the remaining windows (e.g. before the dropped window opened): `init.lua` records each visible workspace's tiled frames, keyed by window set, once the layout settles (`windowLayouts`, in memory only, lost on reload). Only windows AeroSpace manages can be grabbed (not Firefox's floating Picture-in-Picture). Cmd+right-drag resizes. A Cmd-click with no drag is replayed to the app. Accordion containers are not supported as drop targets. Also loads `palette.lua` (Hyper+/ panel; see the `alfred` row). `hs.ipc` is loaded, so `hs -c '<lua>'` works (but `hs -c 'dofile(...)'` and `hs -c 'hs.reload()'` hang: background the reload); `hs -c "dropWindow(id, target, side, ws)"` runs a drop plus split restore; `hs -q -c "dragDebug = '/path/log'"` logs mouse events to a file. Use `hs -q` (quiet): without it Hammerspoon's prints go to the CLI, and once that CLI has gone they fail. Restart with `killall Hammerspoon; open -g -a Hammerspoon`. To close test terminals, kill their processes: `aerospace close` on a Ghostty window with a running process misplaced windows onto another workspace |
| `alfred` | `alfred/palette/palette.py` (data + runner); the panel is in the `hammerspoon` package; `alfred/install.sh` also links the folder into Alfred's synced prefs as a workflow (`~/Dropbox/Alfred/...workflows/user.workflow.dotfiles-palette`) | honeycrisp | added 2026-12-29. **Hyper+/** (an `hs.hotkey` in `hammerspoon/.hammerspoon/palette.lua`) toggles a centred panel (`palette.html` in a borderless `hs.webview`): hotkeys in cards by purpose (Windows, Workspaces, Monitors, Layout, Launchers, each AeroSpace mode with its entry keys, Mouse, Keyboard, Keyboard Maestro) and a search bar at the bottom that works as a command palette (↑↓ or Ctrl-N/P, Enter runs, ⌘Enter opens the config at that line, Esc clears then closes; clicking a row or key chip runs it; clicking outside closes). `palette.py panel` builds the cards, `palette.py list` the Alfred list (keyword `keys` in Alfred), `palette.py run <arg>` runs an item (AeroSpace commands minus `mode`/border noise, shell, KM macro by UID, edit) after Hammerspoon gives focus back to the window that was focused. It reads, on each open: `aerospace.toml` (all modes but `drop`), `skhdrc`, the selected Karabiner profile, Keyboard Maestro macros with an active hotkey (skipping `AA - …` conflict helpers; the Hyper Space menu becomes one row), and a fixed Hammerspoon list. Descriptions come from the command, or for `exec-and-forget`/skhd from the first sentence of the comment paragraph right above the binding (the next binding with the same command reuses it), so keep those comments short. Rows that differ only in a one-key last word merge (`Hyper M N E I  Focus window ← ↓ ↑ →`, `⌥ 1–6 A C D O T  Go to workspace`). Palette-only search items: per-monitor and per-workspace moves not already bound, balance, reloads, edit configs. The panel caches the last JSON and refreshes in the background, so a config change shows on the second open. Test from a shell: `hs -q -c 'palette.show()'`, `hs -q -c 'palette.eval("<js>")'`, `hs -q -c 'palette.hide()'`; HTML changes need a Hammerspoon restart. Alfred's `info.plist` is generated by `alfred/make-plist.py` (Alfred ignores a hotkey written into it by hand; restart Alfred after regenerating, it doesn't watch inside the symlink). Python is `/opt/homebrew/bin/python3` (tomllib). Never run `skhd` without arguments to test: it starts a second instance in the foreground |
| `karabiner` | `~/.config/karabiner` | honeycrisp | stowed. The **Colemak** profile stays on while gaming (since 2026-12-27; "Qwerty 2" was the old gaming profile). Its first rule gives the gaming mouse (vendor 1678, product 181) the Qwerty 2 side-button map only while a PrismLauncher `java` is frontmost (matched by executable path; Minecraft has no bundle ID), and mouse buttons 11-21 elsewhere; that device has no simple modifications in this profile so the rule sees the raw keys. Karabiner writes small objects inline: keep that style when editing by script |
| `minecraft` | not stowed: `gtnh-colemak-keys.py <.minecraft dir>` edits a GTNH instance's `options.txt` | honeycrisp | Colemak-DH binds for GTNH so Karabiner can stay on Colemak: left-hand in-world keys by position (W A R S, inventory F, chat B), NEI and right-hand keys by letter, NEI favorite on H. `-n` dry run, `--revert`. Game must be closed. Re-run after a pack update resets binds |
| `lazygit` | `~/.config/lazygit` | honeycrisp, crunchy-pear | stowed on both. `X` menu syncs GitHub + Overleaf remotes via `overleaf.sh` (finds the remote whose URL has overleaf.com; merges, never rebases). macOS needs `LG_CONFIG_FILE` (set in `.zshrc`) or lazygit reads `~/Library/Application Support/lazygit` |
| `tridactyl` | `~/.config/tridactyl` | honeycrisp, crunchy-pear | stowed |
| `less` | `~/.config/lesskey` | honeycrisp, crunchy-pear | Colemak keys for every pager that uses less (man, bat, git, journalctl): `n`/`e` line down/up, `N`/`E` half page, `m`/`i` scroll left/right, `k`/`K` next/prev match. Source format, read directly by less ≥ 582 (honeycrisp 668, crunchy-pear 710). Stowed on both |
| `zshrc` | `~/.zshrc` + `~/.zshenv` (shared; `if [[ $OSTYPE == darwin* ]]` for OS differences; sources `~/.zshrc.local` if present) | honeycrisp, crunchy-pear | stowed on both; one file, OS blocks for macOS/Linux, plugins from Homebrew or pacman paths. `~/.local/bin` first on PATH (Claude Code, sioyek on crunchy-pear). `.zshenv` (read by every zsh, including `ssh host cmd`) also puts `~/.local/bin` on PATH. `~/.p10k.zsh` stays per machine, untracked. Login shell is zsh on both. Shared SSH connections (`ControlMaster`/`ControlPersist` in `~/.ssh/config`) keep the shell they were opened with: after a `chsh`, run `ssh -O stop <host>` |
| `hypr` | `~/.config/hypr` (Lua config: `hyprland.lua` + `config/*.lua`) | crunchy-pear | stowed (folded directory symlink, adopted 2026-12-20; backup at `~/.config/hypr.bak`). Default apps (`TERMINAL` etc.) are in `config/variables.lua` |
| `tmux` | `~/.tmux.conf` | crunchy-pear only (**no tmux on honeycrisp**: nested tmux) | file drafted in `tmux/.tmux.conf` (includes Colemak copy-mode keys); not on crunchy-pear yet |
| `systemd-user` | `~/.config/systemd/user/tmux.service` | crunchy-pear | planned: starts tmux session `main` at boot (needs `loginctl enable-linger`, currently off); stops Minecraft cleanly on shutdown |
| `bin` | `~/.local/bin/mc-start` (+ `mc-stop`) | crunchy-pear | planned: Minecraft server in tmux session `mc` |
| `macos/nvim-md` | not stowed: `install.sh` in it builds `~/Applications/NvimTerminal.app` (AppleScript droplet + `nvim-term` + `nvim-in-term` in its Resources) and makes it the default app for Markdown | honeycrisp | set up 2026-12-20. Opening a `.md` file (Finder, `open`) runs nvim on it in a new window of the **default terminal**: the app that opens `.command` scripts (Finder > Get Info on a `.command` file > Open with > Change All), looked up on each open; `NVIM_TERM_APP=<bundle id>` overrides. Recipes for Ghostty (AppleScript `new window`), Terminal.app (`do script`), iTerm2, WezTerm; any other app gets a throwaway `.command`. `nvim-in-term` runs nvim in a login zsh (Homebrew PATH), then closes its own window by tty on Ghostty and Terminal.app, which otherwise leave a dead window (Ghostty ignores `wait after command = false` for AppleScript windows, 1.4.0). Ghostty does open `.command` files, but asks for confirmation each time, hence its own recipe. honeycrisp's default terminal (`.command` and `public.unix-executable` handler) is Ghostty since 2026-12-20; macOS asks the user to confirm each default-app change in a pop-up. Tested end to end on Ghostty; Terminal.app/iTerm2/WezTerm recipes untested. First use of each terminal asks to let NvimTerminal control it. Re-run the script after editing any file there. Not run by the top-level `install.sh` |
| `packages` | not stowed | all | written by `install.sh -u`: `Brewfile.<host>` (`brew bundle dump`), `pacman.<host>.txt` (`pacman -Qqen`) and `aur.<host>.txt` (`pacman -Qqem`); `install.sh -p` installs them |

### Pending: sioyek-git on crunchy-pear

Moved here on 2026-12-29 from the archived `omnifocus-lk-nvim` brief. The user will do this when back at the machine. Still pending: `pacman -Q sioyek-git` finds nothing.

1. `ssh -t crunchy-pear sudo pacman -Syu`.
   - The package database was from 2026-12-18, and the mirror already 404'd on `tesseract-5.5.5-1.1` (a `libmupdf` dependency), so installing without a full upgrade fails.
   - An upgrade can touch the kernel, the NVIDIA driver or Hyprland. Be ready to reboot, and run `hyprctl -i 0 configerrors` afterwards.
2. `ssh -t crunchy-pear shelly install aur sioyek-git`.
   - Shelly's own download step failed once (libalpm error 53). If it does again, install the dependencies with pacman first: `sudo pacman -S --needed --asdeps libmupdf qt6-speech qt6-declarative qt6-svg qt6-3d tesseract-data-eng`.
   - Pick English when asked for a tesseract language pack; the default is Afrikaans.
3. Check: `pacman -Q sioyek-git`. Then, in a `.tex` file, `<localleader>lv` opens sioyek, and `s` (synctex_under_ruler, in `sioyek/.config/sioyek/keys_user.config`) jumps back to nvim.
4. Update the sioyek row above and delete this section.

Why: the old AppImage (the v2.0.0 release) lacked `synctex_under_ruler`, the home-row jump from the PDF to the LaTeX source. The Mac's sioyek is a source build that has it, and `sioyek-git` matches it.


## 5. Testing changes safely

- **zsh:** `zsh -n ~/.zshrc` (syntax) before opening a new shell.
- **tmux:** `tmux source ~/.tmux.conf`. Changing `default-shell` needs the server restarted (`systemctl --user restart tmux` once the service exists), which closes all sessions: stop Minecraft first (`mc-stop`) and warn the user that the Claude session in tmux will end.
- **Hyprland:** it reloads on save. After every edit run `hyprctl -i 0 configerrors` (prints nothing when fine). A broken config can kill the desktop; SSH keeps working. The config is Lua now (`hyprland.lua`, `config/autostart.lua`); as of 2026-12-20 it starts neither `hyprlock` nor `wayvnc`, and neither was running (see Open questions).
- **Neovim:** in its own repo, using the `~/.config/nvim-dev` worktree (`NVIM_APPNAME=nvim-dev nvim`).

## 6. Working on crunchy-pear from honeycrisp

- `ssh -t crunchy-pear …` for anything that uses `sudo`.
- The login shell is zsh. Multi-line remote scripts still run most predictably as `ssh crunchy-pear 'bash -s' <<'EOF' … EOF`.

## 7. Bootstrapping and syncing

**New machine:** install the package manager, then git and stow; `git clone https://github.com/ninjaguppy/dotfiles ~/dotfiles`; add the host to `host_name()`/`host_packages()` in `install.sh`; `./install.sh -n -p`, then `./install.sh -p`; create `~/.zshrc.local` with secrets by hand; clone `ninjaguppy/nvim` to `~/.config/nvim`. On a Mac that runs OmniFocus + FocusRelay, give the terminal Full Disk Access (see the `ghostty` row).

**Existing machine:** `git -C ~/dotfiles pull`, then `./install.sh` (re-stows to pick up new files); `./install.sh -u` to refresh its package list, then commit.

## 8. Conventions

- **Keyboard: Colemak-DH.** Keybindings in every tool follow the Neovim scheme where an equivalent exists: `m n e i` = left/down/up/right, `k`/`K` next/prev match, `f`/`F` end of word/WORD, `l`/`L` undo/redo, `u`/`U` insert, `j` fold prefix (full table in `~/.config/nvim/CLAUDE.md`). The source of truth is the applied `lua/colemak.lua` in `ninjaguppy/nvim`; a drafted full rewrite exists but is **not** applied, so don't follow it.
- **Fonts:** a Nerd Font on honeycrisp and crunchy-pear.
- **Privacy:** nothing here sends private notes or handwriting to a cloud API; that goes only to the local Ollama on crunchy-pear.

## 9. Open questions (ask the user)

- The Hyprland config no longer starts `hyprlock` (lock after auto-login) or `wayvnc`: dropped on purpose, or should they go back in `config/autostart.lua`?
- Ghostty replaced WezTerm on both machines (2026-12-20): when to drop the `wezterm` package?
- Which legacy folders (yabai, skhd, iterm2, alacritty, sketchybar, `.doom.d`) to drop rather than migrate?
- Rename `honeycrisp`'s generic hostname `Mac` (`scutil --set LocalHostName` / `HostName`) so per-host logic is readable?

Known issue for the nvim repo, not this one: its `init.lua` hardcodes a macOS Python path under `/Users/lucaskerbs/.venv/`, so it is not portable to crunchy-pear as written.
