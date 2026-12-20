# Shared ~/.zshrc for honeycrisp (macOS, Homebrew) and crunchy-pear (CachyOS,
# pacman). Stowed from ~/dotfiles/zshrc. OS-specific parts are in the
# "macOS" and "Linux" blocks; secrets and per-machine tweaks go in an untracked
# ~/.zshrc.local, sourced at the end. The prompt is configured per machine in
# ~/.p10k.zsh (not in the repo).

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
fi

# ---- History ---------------------------------------------------------------
HISTFILE=$HOME/.zhistory
SAVEHIST=1000
HISTSIZE=999
setopt share_history
setopt hist_expire_dups_first
setopt hist_ignore_dups
setopt hist_verify

# Up/down search history for what's already typed.
bindkey '^[[A' history-search-backward
bindkey '^[[B' history-search-forward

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
command -v eza >/dev/null && alias ls="eza --icons=always"
alias lg="lazygit"
alias ..="cd .."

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
