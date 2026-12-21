# mydots

Hyprland + **Quickshell** rice. One Quickshell config provides the bar,
launcher, window switcher, power menu, lock screen, clipboard picker, keybind
sheet and notification daemon, in three switchable visual themes
(`scifi`, `aero`, `sakura`). The compositor side (animations, workspaces,
keybinds, rules) is plain Hyprland Lua.

Everything here is hand-written config. Package themes and app defaults are
not vendored — install them from the list below.

## Stack

| Layer | Who does it | Where |
|---|---|---|
| Compositor | Hyprland (animations, workspaces, binds, rules) | `.config/hypr/hyprland.lua` |
| Shell | Quickshell: bar, launcher, power, lock, menus, notifications | `.config/quickshell/mydots/` |
| Shell data | small Python helpers (stats, bluetooth, cava, openrouter) | `.config/quickshell/mydots/scripts/` |
| Idle / night light | `hypridle`, `hyprsunset` | `.config/hypr/` |
| Wallpaper | `awww` | `share/mydots/bin/wallpaper-start.sh` |
| Clipboard store | `cliphist` + `wl-clipboard` | — |
| Terminal | kitty | `.config/kitty/` |
| Shell (zsh) | zsh + starship | `.config/zsh/` |

## Requirements

```bash
# Hyprland + shell
sudo pacman -S --needed hyprland xdg-desktop-portal-hyprland xdg-desktop-portal-gtk \
  quickshell hypridle hyprsunset awww \
  wl-clipboard cliphist grim slurp satty brightnessctl \
  pipewire pipewire-pulse wireplumber networkmanager bluez bluez-utils \
  power-profiles-daemon lm_sensors playerctl jq python

# terminal + shell
sudo pacman -S --needed kitty zsh zsh-autosuggestions zsh-syntax-highlighting \
  zsh-completions starship eza bat zoxide fzf btop micro fastfetch

# fonts used by the bar
sudo pacman -S --needed ttf-jetbrains-mono-nerd noto-fonts noto-fonts-emoji
```

Optional:

- `cava` — visualiser next to the media widget
- `pacman-contrib` — `checkupdates` for the update counter
- `dolphin` — file manager bound to `Super+E`
- GTK/Qt themes (Catppuccin, Papirus, Kvantum) — cosmetic only
- `ttf-nerd-fonts-symbols` if icons render as boxes

`quickshell` from the repos is enough. On a distro whose build lags the Qt
version, use `quickshell-git`.

## Install

```bash
git clone https://github.com/ayakase/mydots.git
cd mydots
./install.sh
```

The script backs up `~/.config/{hypr,kitty,quickshell,zsh}`,
`~/.local/share/mydots` and `~/.local/bin` to
`~/.local/state/mydots-backups/`, then copies the files in.

Log out and back in: Hyprland starts Quickshell from `hyprland.lua`
(`session-start.sh`), there is no separate service.

Rollback: `./uninstall.sh --yes` or restore the backup tarball.

## Keybinds

Full list: `.config/quickshell/mydots/data/keybinds.txt`
(also in-shell with `Super + /`).

| Key | Action |
|---|---|
| `Super` (tap) / `Super + A` | app launcher |
| `Super + Tab` | window switcher |
| `Super + V` | clipboard history |
| `Super + /` | keybind sheet |
| `Super + T` | theme picker menu (`scifi` / `aero` / `sakura`) |
| `Super + L` | lock (PAM) |
| `Ctrl + Alt + Delete` | power menu |
| `Alt + Left` / `Alt + A` | app back (browser history) |
| `Alt + Right` / `Alt + S` | app forward |
| `Super + Return` / `Super + B` / `Super + C` | terminal / Vivaldi / editor |
| `Super + W` | toggle floating |

## Repo layout

```
home/.config/hypr/                 Hyprland Lua config, hypridle, hyprsunset
home/.config/quickshell/mydots/
    shell.qml                      entry point: active theme + shared lock/notifications
    core/                          shared tokens, theme loader, stats, widgets, panels
        Theme.qml ActiveTheme.qml SystemStats.qml Panels.qml
        LockScreen.qml Notifications.qml
        panels/                    detail panels (system, clock, media, network, openrouter…)
        widgets/                   bar widgets
    themes/scifi/                  dark pill islands, morph panels, radial dial launcher
    themes/aero/                   glossy glass bar, dropdown panels, grid launcher
    themes/sakura/                 pink pods + hanging notch, dropdowns, list launcher
    scripts/                       data helpers (python)
    data/keybinds.txt              keybind sheet source
home/.config/zsh/                  zsh bootstrap, aliases, functions
home/.config/kitty/                terminal
home/.local/bin/                   user scripts (shot, hypr-opacity, music-viz…)
home/.local/share/mydots/          session scripts + wallpaper
```

## Themes

`Super + T` opens the theme picker menu: arrows move, `Enter`/click applies,
`1`–`3` quick-pick, `Esc` closes. The three themes have different bar and menu
layouts, not just recolours:

- **scifi** — dark pill islands, morphing panels, radial dial launcher,
  horizontal tile power menu.
- **aero** — Frutiger Aero: one continuous glossy glass bar, dropdown panels,
  4×4 start-menu grid launcher, circular-orb power menu.
- **sakura** — soft pink/cream left/right pods with a hanging center notch,
  petal dropdown panels, vertical list launcher and power list.

Shared tokens live in each `themes/<name>/theme.json`; the choice is saved to
`~/.local/state/mydots/theme`. IPC:
`qs -c mydots ipc call theme menu | toggle | dismiss | state |
next | prev | set <name> | current | list`.

## Notes

- `LockScreen.qml` authenticates through PAM (`login`). Emergency unlock:
  `qs -c mydots ipc call lock deactivate`, or kill Quickshell.
- The bar and menus are driven over IPC, e.g.
  `qs -c mydots ipc call launcher apps`.
- Hovering a pill morphs it into its detail panel; moving away folds it.
  Panels: system, clock, media, network, openrouter, power, caffeine,
  workspaces, bluetooth, quick settings (volume / mic / brightness / updates),
  tray. Clicking a pill keeps its own action (power cycles
  the profile, caffeine toggles, media play/pause, bluetooth opens blueman).
- `qs -c mydots ipc call panels toggle system` (or `clock`, `media`, `network`,
  `openrouter`, `power`, `caffeine`, `workspaces`, `bluetooth`, `quick`,
  `tray`) opens one
  directly; `panels close` folds it. Only one panel is open at a time.

## License

GPL-3.0, see `LICENSE`.
