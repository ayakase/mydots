# Personal shell configuration.

# Startup art helper.
function do_render {
    local type="${1:-image}"
    local term="${TERM_PROGRAM:-$(ps -o comm= -p $PPID 2>/dev/null)}"
    case "$type" in
        image) [[ " kitty konsole ghostty WezTerm " == *" $term "* ]] ;;
        art)   [[ " vscode code codium " != *" $term "* ]] ;;
        *)     return 1 ;;
    esac
}

startup_art() {
    if [[ $- == *i* ]]; then
        if command -v pokego >/dev/null; then
            pokego --no-title -r 1,3,6
        elif command -v pokemon-colorscripts >/dev/null; then
            pokemon-colorscripts --no-title -r 1,3,6
        elif command -v fastfetch >/dev/null; then
            if do_render "image"; then
                fastfetch --logo-type kitty
            fi
        fi
    fi
}

# fzf key binding and completion.
unset -f command_not_found_handler
bindkey '^R' fzf-history-widget
source <(fzf --zsh)

# Node 22 directly on PATH; load nvm lazily when called.
export NVM_DIR="$HOME/.nvm"
for _node_bin in "$NVM_DIR"/versions/node/v22*/bin(N[1]); do
    [[ -d "$_node_bin" ]] && path=("$_node_bin" $path)
done
unset _node_bin

nvm() {
    unfunction nvm
    source /usr/share/nvm/nvm.sh --no-use
    source /usr/share/nvm/bash_completion
    nvm "$@"
}

eval "$(zoxide init zsh)"

# Lazy-load thefuck alias f.
f() {
    unfunction f
    eval "$(thefuck --alias f)"
    f "$@"
}

alias b='btop'
alias h='history'
alias di='docker image ls -a'
alias dc='docker ps -a'
alias vc='code'
alias fastfetch='fastfetch --logo-type kitty'

e() {
    nohup dolphin "$@" >/dev/null 2>&1 </dev/null &!
}

v() {
    local url

    if [[ -z "$1" ]]; then
        url=""
    elif [[ "$1" =~ ^[0-9]+$ ]]; then
        url="http://localhost:$1"
    else
        url="$1"
        if [[ ! "$url" =~ ^https?:// ]]; then
            [[ "$url" != *.* ]] && url="${url}.com"
            url="https://${url}"
        fi
    fi

    if [[ -n "$url" ]]; then
        nohup vivaldi "$url" >/dev/null 2>&1 </dev/null &!
    else
        nohup vivaldi >/dev/null 2>&1 </dev/null &!
    fi
}

# opencode
export PATH="$HOME/.opencode/bin:$PATH"

# Startup art at the very end, after prompt setup.
startup_art
