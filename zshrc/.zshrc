# Enable Powerlevel10k instant prompt. Should stay close to the top of ~/.zshrc.
# Initialization code that may require console input (password prompts, [y/n]
# confirmations, etc.) must go above this block; everything else may go below.
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

export PATH=$PATH:~/.emacs.d/bin/
export PATH="${PATH}:${HOME}/.local/bin/"
export PATH=$PATH:/opt/homebrew/Cellar/python@3.9/3.9.10/Frameworks/Python.framework/Versions/3.9/bin/
export PATH=$PATH:/Users/lucaskerbs/Library/Python/3.11/bin
export PATH=$PATH:/Applications/Alacritty.app/Contents/MacOS/alacritty
# export PATH="/Library/TeX/texbin:$PATH"
# User configuration

EDITOR='nvim'

# lazygit on macOS defaults to ~/Library/Application Support/lazygit;
# use the stowed ~/.config/lazygit (as on Linux) instead.
[[ $OSTYPE == darwin* ]] && export LG_CONFIG_FILE="$HOME/.config/lazygit/config.yml"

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


alias convim=" cd ~/.config/nvim && nvim"

# Dev branch of the nvim config (git worktree at ~/.config/nvim-dev, own plugins/state)
alias nvim-dev="NVIM_APPNAME=nvim-dev nvim"
alias convim-dev="cd ~/.config/nvim-dev && NVIM_APPNAME=nvim-dev nvim"


export PATH="/opt/homebrew/opt/node@18/bin:$PATH"
export PATH="/Applications/Alacritty.app/Contents/MacOS/alacritty:$PATH"
source /opt/homebrew/share/powerlevel10k/powerlevel10k.zsh-theme

alias tailscale="/Applications/Tailscale.app/Contents/MacOS/Tailscale"

# History Settings
HISTFILE=$HOME/.zhistory
SAVEHIST=1000
HISTSIZE=999
setopt share_history
setopt hist_expire_dups_first
setopt hist_ignore_dups
setopt hist_verify

# completion using arrow keys (based on history)
bindkey '^[[A' history-search-backward
bindkey '^[[B' history-search-forward

# ---- Zoxide (better cd) ----
eval "$(zoxide init zsh)"

# ---- Set up aliases for cd and ls -------

alias cd="z"
alias ls="eza --icons=always"
alias lg="lazygit"
alias ..="cd .."

# To customize prompt, run `p10k configure` or edit ~/.p10k.zsh.
[[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh
source /opt/homebrew/share/zsh-autosuggestions/zsh-autosuggestions.zsh
source /opt/homebrew/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
