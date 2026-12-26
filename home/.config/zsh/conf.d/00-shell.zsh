#!/usr/bin/env zsh
# zsh bootstrap.
# Shell bootstrap: plugins, history, functions, prompt.
# Loaded from ~/.config/zsh/.zshenv (conf.d/*.zsh).

[[ -o interactive ]] || return 0

# History.
HISTFILE="${HISTFILE:-$ZDOTDIR/.zsh_history}"
HISTSIZE=10000
SAVEHIST=10000
export HISTFILE HISTSIZE SAVEHIST

# Completions.
fpath=("$ZDOTDIR/completions" $fpath)
autoload -Uz compinit

# oh-my-zsh + plugins.
export ZSH="${ZSH:-/usr/share/oh-my-zsh}"
export ZSH_CUSTOM="${ZSH_CUSTOM:-$ZSH/custom}"
export ZSH_THEME=""
export DISABLE_AUTO_UPDATE=true
export DISABLE_UPDATE_PROMPT=true
export ZSH_DISABLE_COMPFIX=true
ZSH_AUTOSUGGEST_STRATEGY=(history completion)

if [[ "${ZSH_NO_PLUGINS}" != "1" && -r "$ZSH/oh-my-zsh.sh" ]]; then
    typeset -ga plugins
    plugins=(git zsh-autosuggestions zsh-syntax-highlighting sudo $plugins)
    plugins=(${(u)plugins})
    source "$ZSH/oh-my-zsh.sh"
else
    compinit
fi

# Custom functions/aliases (l, ll, ld, lt, cat, df, fzf helpers...).
for file in "$ZDOTDIR/functions/"*.zsh(N); do
    [[ -r "$file" ]] && source "$file"
done

# Custom completions.
for file in "$ZDOTDIR/completions/"*.zsh(N); do
    [[ -r "$file" ]] && source "$file"
done

# Prompt: user prompt.zsh first, then starship, then powerlevel10k.
if ! source "$ZDOTDIR/prompt.zsh" >/dev/null 2>&1; then
    if command -v starship >/dev/null 2>&1; then
        export STARSHIP_CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/starship"
        export STARSHIP_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/starship/starship.toml"
        eval "$(starship init zsh)"
    elif [[ -r "${P10k_THEME:-/usr/share/zsh-theme-powerlevel10k/powerlevel10k.zsh-theme}" ]]; then
        source "${P10k_THEME:-/usr/share/zsh-theme-powerlevel10k/powerlevel10k.zsh-theme}"
        [[ -r "$HOME/.p10k.zsh" ]] && source "$HOME/.p10k.zsh"
        [[ -r "$ZDOTDIR/.p10k.zsh" ]] && source "$ZDOTDIR/.p10k.zsh"
    fi
fi
