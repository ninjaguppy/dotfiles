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
| `crunchy-pear` | `crunchy-pear` | CachyOS (Arch), Hyprland, NVIDIA; **pacman** (Shelly is the GUI on the same database; use pacman in docs and scripts) | **fish**, switching to zsh (not done) | yes |
| `ha` | n/a | Home Assistant OS, SSH as root | n/a | no |
| phone | n/a | SSH client (Blink) | n/a | no |

All on Tailscale; `honeycrisp`'s `~/.ssh/config` defines `milkbook`, `crunchy-pear`, `ha`, `milkbook-lan` (ProxyJump via crunchy-pear) and `llm` (forwards 11434 to Ollama). Daily work is local on `honeycrisp`; `crunchy-pear` is for its own config, long jobs, and the phone (tmux + Claude Code with Remote Control). Per-host logic keys on the `hostname -s` values above.

## 3. Current state vs. target

**Now (Dec 2026):** copy-based. `backup.sh` copies files from `$HOME` into the repo and commits. Top-level folders (`aerospace`, `alacritty`, `iterm2`, `karabiner`, `sketchybar`, `skhd`, `yabai`, `wezterm`, `sioyek`, `.doom.d`, `.vimrc`, `lucastex.sty`) are those copies; some are legacy (yabai/skhd were replaced by AeroSpace). `crunchy-pear`'s clone is behind `honeycrisp`'s; pull before working there.

**Target: GNU Stow.** One package per program, mirroring `$HOME`: `<pkg>/.config/<prog>/...` or `<pkg>/.<file>`.

- Link: `stow -d ~/dotfiles -t ~ <pkg>`; unlink: `stow -d ~/dotfiles -t ~ -D <pkg>`; dry run: add `-n -v`.
- **Adopting an existing config:** back it up, then move the whole directory into the package and stow in one command, so Stow makes a single folded directory symlink and files the program creates later land in the repo:
  `cp -a ~/.config/X ~/.config/X.bak && mv ~/.config/X ~/dotfiles/X/.config/X && stow -d ~/dotfiles -t ~ X`
- Then check: `ls -ld ~/.config/X` shows a symlink into `~/dotfiles/X`.
- Migrate one package at a time, commit each. Retire `backup.sh` once everything in use is stowed.

## 4. Packages and which machine owns them

| Package | Target | Machines | Status |
|---|---|---|---|
| `aerospace` | `~/.config/aerospace` | honeycrisp | copy; to stow. Holds the Hyper+B paper-popup binding |
| `wezterm` | `~/.config/wezterm` | honeycrisp (Macs) | copy; to stow. Current terminal; kitty/Ghostty is an undecided switch |
| `sioyek` | `~/.config/sioyek/keys_user.config` (same path on macOS and Linux) | honeycrisp, crunchy-pear | to stow; Colemak keys |
| `karabiner` | `~/.config/karabiner` | honeycrisp | copy; to stow |
| `lazygit` | `~/.config/lazygit` | honeycrisp, crunchy-pear | stowed on honeycrisp. `X` menu syncs GitHub + Overleaf remotes via `overleaf.sh` (finds the remote whose URL has overleaf.com; merges, never rebases). macOS needs `LG_CONFIG_FILE` (set in `.zshrc`) or lazygit reads `~/Library/Application Support/lazygit` |
| `zsh` | `~/.zshrc` (shared; `if [[ $OSTYPE == darwin* ]]` for OS differences; sources `~/.zshrc.local` if present) | honeycrisp, crunchy-pear | to create. Must put `~/.local/bin` on PATH (Claude Code lives there on crunchy-pear) |
| `hypr` | `~/.config/hypr` | crunchy-pear | **not stowed yet** (`~/.config/hypr` is still a plain directory) |
| `tmux` | `~/.tmux.conf` | crunchy-pear only (**no tmux on honeycrisp**: nested tmux) | file drafted in `tmux/.tmux.conf`; not on crunchy-pear yet |
| `systemd-user` | `~/.config/systemd/user/tmux.service` | crunchy-pear | planned: starts tmux session `main` at boot (needs `loginctl enable-linger`, currently off); stops Minecraft cleanly on shutdown |
| `bin` | `~/.local/bin/mc-start` (+ `mc-stop`) | crunchy-pear | planned: Minecraft server in tmux session `mc` |
| `packages` | not stowed | all | planned: `Brewfile.honeycrisp`, `Brewfile.milkbook` (`brew bundle dump --file=packages/Brewfile.<name> --force`), `pacman.crunchy-pear.txt` (`pacman -Qqe`); used to bootstrap a machine |

Keep a per-host package list (a small script or Makefile mapping `hostname -s` to stow packages) once more than a couple of packages are stowed.

## 5. Testing changes safely

- **zsh:** `zsh -n ~/.zshrc` (syntax) before opening a new shell.
- **tmux:** `tmux source ~/.tmux.conf`. Changing `default-shell` needs the server restarted (`systemctl --user restart tmux` once the service exists), which closes all sessions: stop Minecraft first (`mc-stop`) and warn the user that the Claude session in tmux will end.
- **Hyprland:** it reloads on save. After every edit run `hyprctl -i 0 configerrors` (prints nothing when fine). A broken config can kill the desktop that wayvnc shares; SSH keeps working. `hyprland.conf` must keep `exec-once = hyprlock` (locks after auto-login) and `exec-once = wayvnc 0.0.0.0 5900`.
- **Neovim:** in its own repo, using the `~/.config/nvim-dev` worktree (`NVIM_APPNAME=nvim-dev nvim`).

## 6. Working on crunchy-pear from honeycrisp

- `ssh -t crunchy-pear …` for anything that uses `sudo`.
- While the login shell is fish, run multi-line remote scripts as `ssh crunchy-pear 'bash -s' <<'EOF' … EOF`; fish parses heredocs and some quoting differently.

## 7. Bootstrapping and syncing

**New machine:** install the package manager, then git and stow; `git clone https://github.com/ninjaguppy/dotfiles ~/dotfiles`; install packages from the machine's list in `packages/`; back up existing configs, then stow that host's packages; create `~/.zshrc.local` with secrets by hand; clone `ninjaguppy/nvim` to `~/.config/nvim`.

**Existing machine:** `git -C ~/dotfiles pull`, then re-stow that host's packages (`stow -R`) to pick up new files; refresh its package list in `packages/` and commit if it changed.

## 8. Conventions

- **Keyboard: Colemak-DH.** Keybindings in every tool follow the Neovim scheme where an equivalent exists: `m n e i` = left/down/up/right, `k`/`K` next/prev match, `f`/`F` end of word/WORD, `l`/`L` undo/redo, `u`/`U` insert, `j` fold prefix (full table in `~/.config/nvim/CLAUDE.md`). The source of truth is the applied `lua/colemak.lua` in `ninjaguppy/nvim`; a drafted full rewrite exists but is **not** applied, so don't follow it.
- **Fonts:** a Nerd Font on honeycrisp and crunchy-pear.
- **Privacy:** nothing here sends private notes or handwriting to a cloud API; that goes only to the local Ollama on crunchy-pear.

## 9. Open questions (ask the user)

- Keep or drop the fish config after the zsh switch?
- kitty or Ghostty to replace WezTerm, and when?
- Which legacy folders (yabai, skhd, iterm2, alacritty, sketchybar, `.doom.d`) to drop rather than migrate?
- Rename `honeycrisp`'s generic hostname `Mac` (`scutil --set LocalHostName` / `HostName`) so per-host logic is readable?

Known issue for the nvim repo, not this one: its `init.lua` hardcodes a macOS Python path under `/Users/lucaskerbs/.venv/`, so it is not portable to crunchy-pear as written.
