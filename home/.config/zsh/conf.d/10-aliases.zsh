#!/usr/bin/env zsh
# Interactive aliases.

[[ -o interactive ]] || return 0

alias c='clear' \
    in='yay -S' \
    un='yay -Rns' \
    up='yay -Syu' \
    pl='yay -Qs' \
    pa='yay -Ss' \
    vc='code' \
    fastfetch='fastfetch --logo-type kitty' \
    ..='cd ..' \
    ...='cd ../..' \
    .3='cd ../../..' \
    .4='cd ../../../..' \
    .5='cd ../../../../..' \
    mkdir='mkdir -p'
