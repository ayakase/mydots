# Standard zsh interactive configuration.
# Base shell setup lives in conf.d/*.zsh; personal/rice config lives in custom.zsh.

for file in "${ZDOTDIR:-$HOME/.config/zsh}/conf.d/"*.zsh; do
    [ -r "$file" ] && source "$file"
done

[[ -r "${ZDOTDIR:-$HOME/.config/zsh}/custom.zsh" ]] && source "${ZDOTDIR:-$HOME/.config/zsh}/custom.zsh"
