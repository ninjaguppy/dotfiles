# Shared ~/.zshrc for honeycrisp (macOS, Homebrew) and crunchy-pear (CachyOS,
# pacman). Stowed from ~/dotfiles/zshrc. OS-specific parts are in the
# "macOS" and "Linux" blocks; secrets and per-machine tweaks go in an untracked
# ~/.zshrc.local, sourced at the end. The prompt is configured per machine in
# ~/.p10k.zsh (not in the repo).

# Greeting on crunchy-pear, as CachyOS's fish config did. Must print before the
# instant prompt below. Not in Neovim's :terminal.
if [[ $OSTYPE == linux* && -z $NVIM ]] && (( $+commands[fastfetch] )); then
  fastfetch
fi

# Enable Powerlevel10k instant prompt. Should stay close to the top of ~/.zshrc.
# Initialization code that may require console input (password prompts, [y/n]
# confirmations, etc.) must go above this block; everything else may go below.
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# Source the first of the given files that exists.
source_first() {
  local f
  for f in "$@"; do
    [[ -r $f ]] && { source "$f"; return 0; }
  done
  return 1
}

# ---- PATH ------------------------------------------------------------------
# ~/.local/bin first: Claude Code and personal scripts (e.g. sioyek on crunchy-pear).
typeset -U path
path=("$HOME/.local/bin" $path)

export EDITOR=nvim

# ---- macOS -----------------------------------------------------------------
if [[ $OSTYPE == darwin* ]]; then
  # lazygit on macOS defaults to ~/Library/Application Support/lazygit;
  # use the stowed ~/.config/lazygit (as on Linux) instead.
  export LG_CONFIG_FILE="$HOME/.config/lazygit/config.yml"

  alias tailscale="/Applications/Tailscale.app/Contents/MacOS/Tailscale"
  # Park this terminal as the strip over the screen break (also Hyper+W).
  alias brk="~/.config/aerospace/term-strip.sh"

  # Tell sketchybar when packages or git change.
  function brew() {
    command brew "$@"
    if [[ $* =~ "upgrade" ]] || [[ $* =~ "update" ]] || [[ $* =~ "outdated" ]]; then
      sketchybar --trigger brew_upgrade
    fi
  }
  function mas() {
    command mas "$@"
    if [[ $* =~ "upgrade" ]] || [[ $* =~ "update" ]] || [[ $* =~ "outdated" ]]; then
      sketchybar --trigger brew_upgrade
    fi
  }
  function push() {
    command git push
    sketchybar --trigger git_push
  }
fi

# ---- Linux -----------------------------------------------------------------
if [[ $OSTYPE == linux* ]]; then
  # Suggest the package that provides an unknown command (pkgfile).
  source_first /usr/share/doc/pkgfile/command-not-found.zsh

  # From CachyOS's fish config.
  alias fixpacman="sudo rm /var/lib/pacman/db.lck"
  alias update="sudo cachyos-rate-mirrors && sudo pacman -Syu"
  alias mirror="sudo cachyos-rate-mirrors"
  alias jctl="journalctl -p 3 -xb"                       # errors from this boot
  alias hw="hwinfo --short"
  alias big="expac -H M '%m\t%n' | sort -h | nl"         # installed packages by size
  alias rip="expac --timefmt='%Y-%m-%d %T' '%l\t%n %v' | sort | tail -200 | nl"  # recently installed
  alias gitpkg='pacman -Q | grep -ci "\-git"'            # number of -git packages
  alias psmem="ps auxf | sort -nr -k 4"
  alias psmem10="ps auxf | sort -nr -k 4 | head -10"
  # Remove orphaned packages (does nothing if there are none).
  cleanup() {
    local -a orphans=(${(f)"$(pacman -Qtdq)"})
    if (( $#orphans )); then sudo pacman -Rns $orphans; else echo "No orphans."; fi
  }
fi

# ---- History ---------------------------------------------------------------
HISTFILE=$HOME/.zhistory
SAVEHIST=50000
HISTSIZE=50000
setopt extended_history     # save timestamps
setopt share_history
setopt hist_expire_dups_first
setopt hist_ignore_dups
setopt hist_verify
# `history` lists everything with dates, like fish's.
alias history="fc -lt '%F %T' 1"

# Up/down search history for what's already typed.
bindkey '^[[A' history-search-backward
bindkey '^[[B' history-search-forward
# Space expands !!, !$ etc. in place (fish's bang-bang), so you see the command
# before running it.
bindkey ' ' magic-space

# ---- Notify when a long command finishes (fish's "done") -------------------
# After a command of 10s or more, send a desktop notification if the terminal
# isn't the focused window. Only on a local desktop session (not over SSH), and
# not for interactive programs.
autoload -Uz add-zsh-hook
zmodload zsh/datetime
typeset -g _done_cmd _done_start _done_win
_done_skip='^(n?vim?|nvim-dev|lazygit|lg|ssh|tmux|man|less|bat|top|htop|btop|claude|sioyek)( |$)'
_done_focused() {
  if [[ $OSTYPE == darwin* ]]; then
    # Bundle id of the front app; compared with this terminal's __CFBundleIdentifier.
    lsappinfo info -only bundleid "$(lsappinfo front)" 2>/dev/null | awk -F'"' '/bundleID=/ {print $2}'
  elif [[ -n $HYPRLAND_INSTANCE_SIGNATURE ]]; then
    hyprctl activewindow 2>/dev/null | awk '/^\taddress: / {print $2}'
  fi
}
_done_preexec() {
  _done_cmd=$1 _done_start=$EPOCHSECONDS _done_win=
  [[ $OSTYPE == linux* ]] && _done_win=$(_done_focused)
}
_done_precmd() {
  local st=$? cmd=$_done_cmd elapsed
  _done_cmd=
  [[ -z $cmd ]] && return
  elapsed=$(( EPOCHSECONDS - _done_start ))
  (( elapsed >= 10 )) || return
  [[ $cmd =~ $_done_skip ]] && return
  # git: only the slow network commands.
  [[ $cmd == git\ * && ! $cmd =~ '^git (push|pull|fetch|clone)' ]] && return
  local title="Done in ${elapsed}s"; (( st )) && title="Failed ($st) after ${elapsed}s"
  if [[ $OSTYPE == darwin* ]]; then
    [[ -z $__CFBundleIdentifier || $(_done_focused) == $__CFBundleIdentifier ]] && return
    osascript -e 'on run argv' -e 'display notification (item 1 of argv) with title (item 2 of argv)' \
      -e 'end run' "$cmd" "$title" &>/dev/null
  elif (( $+commands[notify-send] )) && [[ -n $_done_win ]]; then
    [[ $(_done_focused) == $_done_win ]] && return
    notify-send --urgency=low --app-name=zsh --icon=utilities-terminal "$title" "$cmd"
  fi
}
if [[ -z $SSH_CONNECTION ]]; then
  add-zsh-hook preexec _done_preexec
  add-zsh-hook precmd _done_precmd
fi

# ---- Completion ------------------------------------------------------------
if [[ $OSTYPE == darwin* ]] && command -v brew >/dev/null; then
  fpath=("$(brew --prefix)/share/zsh/site-functions" $fpath)
fi
autoload -Uz compinit && compinit

# ---- Tools and aliases -----------------------------------------------------
if command -v zoxide >/dev/null; then
  eval "$(zoxide init zsh)"
  alias cd="z"
fi
if command -v eza >/dev/null; then
  alias ls="eza --icons=always"
  # From CachyOS's fish config.
  alias la="eza -a --group-directories-first --icons=always"
  alias ll="eza -l --group-directories-first --icons=always"
  alias lt="eza -aT --group-directories-first --icons=always"
  alias l.="eza -a | grep -e '^\.'"   # only dotfiles
fi
alias lg="lazygit"
alias ..="cd .."
alias ...="cd ../.."
alias ....="cd ../../.."
alias .....="cd ../../../.."
alias grep="grep --color=auto"
alias tarnow="tar -acf"   # tarnow out.tar.gz files...  (format from extension)
alias untar="tar -xvf"    # any compression
alias wget="wget -c"      # resume partial downloads
backup() { cp -- "$1" "$1.bak"; }

# man pages through bat, coloured (bat isn't installed on honeycrisp yet).
if (( $+commands[bat] )); then
  export MANROFFOPT="-c"
  export MANPAGER="sh -c 'col -bx | bat -l man -p'"
fi

alias convim="cd ~/.config/nvim && nvim"
# Dev branch of the nvim config (git worktree at ~/.config/nvim-dev, own plugins/state)
alias nvim-dev="NVIM_APPNAME=nvim-dev nvim"
alias convim-dev="cd ~/.config/nvim-dev && NVIM_APPNAME=nvim-dev nvim"

# ---- Prompt and plugins (Homebrew path first, then pacman's) ---------------
source_first /opt/homebrew/share/powerlevel10k/powerlevel10k.zsh-theme \
             /usr/share/zsh-theme-powerlevel10k/powerlevel10k.zsh-theme
# To customize prompt, run `p10k configure` or edit ~/.p10k.zsh.
[[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh
source_first /opt/homebrew/share/zsh-autosuggestions/zsh-autosuggestions.zsh \
             /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh
# Syntax highlighting must be sourced last.
source_first /opt/homebrew/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
             /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh

# ---- Per-machine, untracked ------------------------------------------------
[[ -r ~/.zshrc.local ]] && source ~/.zshrc.local
