# Fallback handlers: missing command hint, slow-start warning, init errors.

function command_not_found_handler {
    local purple='\e[1;35m' bright='\e[0;1m' green='\e[1;32m' reset='\e[0m'
    printf "${green}zsh${reset}: command ${purple}NOT${reset} found: ${bright}'%s'${reset}\n" "$1"

    command -v pacman >/dev/null 2>&1 || return 127

    printf "${bright}Searching packages that provide '%s'...\n${reset}" "$1"
    local found
    found=$(pacman -F --machinereadable "$1" 2>/dev/null | head -5)
    if [[ -n "$found" ]]; then
        printf "%s\n" "$found"
        printf "${green}[ %s ]${reset} might be provided by the packages above.\n" "$1"
    else
        printf "${purple}No package provides '%s'.${reset}\n" "$1"
    fi
    return 127
}

# Warn once per login if zsh startup is slow.
function _slow_load_warning {
    local lock_file="/tmp/.mydots_slow_load_warning.lock"
    local load_time=$SECONDS

    [[ -f $lock_file ]] && return 0
    touch $lock_file

    if (( load_time > 3 )); then
        cat <<EOF
    ⚠️  Shell startup took more than 3 seconds. Things to check:
        1. Slow or duplicated plugin initialisation.
        2. `source oh-my-zsh.sh` called twice (once here, once in ~/.zshrc).
        3. Slow command substitutions in ~/.config/zsh/user.zsh.
EOF
    fi
}

function handle_init_error {
    if [[ $? -ne 0 ]]; then
        echo "Error during initialization. Please check your configuration."
    fi
}

function no_such_file_or_directory_handler {
    local red='\e[1;31m' reset='\e[0m'
    printf "${red}zsh: no such file or directory: %s${reset}\n" "$1"
}
