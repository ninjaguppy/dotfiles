# Read by every zsh, including non-interactive ones (`ssh host cmd`, scripts),
# which skip ~/.zshrc. Keep it to environment only. Stowed from ~/dotfiles/zshrc.

# ~/.local/bin: Claude Code and personal scripts (e.g. sioyek on crunchy-pear).
# On macOS /etc/zprofile reorders PATH afterwards; ~/.zshrc puts this first again.
typeset -U path
path=("$HOME/.local/bin" $path)
# Rust tools from `cargo install`, if any (as CachyOS's fish config adds).
[[ -d $HOME/.cargo/bin ]] && path+=("$HOME/.cargo/bin")

export EDITOR=nvim
