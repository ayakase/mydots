# User configuration.
# Plugins and early overrides live in $ZDOTDIR/user.zsh (loaded first).

#  Plugins 
# oh-my-zsh plugins are loaded  in $ZDOTDIR/.user.zsh file, see the file for more information

#  Aliases 
# Override aliases here in '$ZDOTDIR/.zshrc' (already set in .zshenv)

# # Helpful aliases
# alias c='clear'                                                        # clear terminal
# alias l='eza -lh --icons=auto'                                         # long list
# alias ls='eza -1 --icons=auto'                                         # short list
# alias ll='eza -lha --icons=auto --sort=name --group-directories-first' # long list all
# alias ld='eza -lhD --icons=auto'                                       # long list dirs
# alias lt='eza --icons=auto --tree'                                     # list folder as tree
# alias un='$aurhelper -Rns'                                             # uninstall package
# alias up='$aurhelper -Syu'                                             # update system/package/aur
# alias pl='$aurhelper -Qs'                                              # list installed package
# alias pa='$aurhelper -Ss'                                              # list available package
# alias pc='$aurhelper -Sc'                                              # remove unused cache
# alias po='$aurhelper -Qtdq | $aurhelper -Rns -'                        # remove unused packages, also try > $aurhelper -Qqd | $aurhelper -Rsu --print -
# alias vc='code'                                                        # gui code editor
# alias fastfetch='fastfetch --logo-type kitty'

# # Directory navigation shortcuts
# alias ..='cd ..'
# alias ...='cd ../..'
# alias .3='cd ../../..'
# alias .4='cd ../../../..'
# alias .5='cd ../../../../..'

# # Always mkdir a path (this doesn't inhibit functionality to make a single dir)
# alias mkdir='mkdir -p'

#  This is your file 
# Add your configurations here
# export EDITOR=nvim
# export EDITOR=code

unset -f command_not_found_handler # Uncomment to prevent searching for commands not found in package manager

bindkey '^R' fzf-history-widget
source <(fzf --zsh)


export NVM_DIR="$HOME/.nvm"
source /usr/share/nvm/init-nvm.sh
nvm use 22 >/dev/null
eval "$(zoxide init zsh)"
eval "$(thefuck --alias f)"

alias b='btop'
alias h='history'
alias di='docker image ls -a'
alias dc='docker ps -a'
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
export PATH=/home/lunaprism/.opencode/bin:$PATH
