# mydots

Hyprland + **Quickshell** rice. One Quickshell config provides the bar,
launcher, window switcher, power menu, lock screen, clipboard picker, keybind
sheet and notification daemon. Look and feel has two independent axes:

- **colour palette** — presets grouped as sci-fi / Frutiger Aero / Sakura, plus
  a custom base+accent palette. Colours drive the shell, the Hyprland window
  borders and kitty.
- **layout** — which bar, launcher, power menu and clipboard/keys card you use.
  Any palette works with any layout.

Both live in one drawer, `Super + U` (U for UI): a colour is applied the moment
you hover it, and every layout except the top bar shows a small preview of what
it looks like.

The compositor side (animations, workspaces, keybinds, rules) is plain
Hyprland Lua.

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
| `Super + U` | shell menu (colours + layout) |
| `Super + L` | lock (PAM) |
| `Ctrl + Alt + Delete` | power menu |
| `Alt + Left` / `Alt + A` | app back (browser history) |
| `Alt + Right` / `Alt + S` | app forward |
| `Super + Return` / `Super + T` | terminal (kitty) |
| `Super + B` / `Super + C` | Vivaldi / editor |
| `Super + W` | toggle floating |

## Repo layout

```
home/.config/hypr/                 Hyprland Lua config, hypridle, hyprsunset
home/.config/quickshell/mydots/
    shell.qml                      entry point: loads one bar + launcher + power + menu
    core/                          shared tokens, palette/layout state, stats, widgets, panels
        Theme.qml Motion.qml Colorway.qml ShellLayout.qml SystemStats.qml Panels.qml
        SurfaceState.qml SurfaceHost.qml AttachedPanel.qml LockScreen.qml ShellMenu.qml
        Notifications.qml NotificationCard.qml
        panels/                    detail panels (system, clock, media, network, openrouter…)
        widgets/                   bar widgets
    palettes/palettes.json         colour presets (sci-fi / aero / sakura families)
    layouts/bars/                  islands (pills) · glass (band) · notch (three hanging segments) · scoop (unified Waybar-style band)
    layouts/launchers/             dial · grid · list
    layouts/power/                 tiles · orb · list
    layouts/menus/                 solid · glass · petal (clipboard + keybind cards)
    scripts/                       data helpers (python)
    data/keybinds.txt              keybind sheet source
home/.config/zsh/                  zsh bootstrap, aliases, functions
home/.config/kitty/                terminal
home/.local/bin/                   user scripts (shot, hypr-opacity, music-viz…)
home/.local/share/mydots/          session scripts + wallpaper
```

## Shell menu

`Super + U` opens the drawer from the left edge. Colours are
at the top, layouts below (scroll with the wheel if the screen is short).
`Esc` closes, `1`–`9` quick-pick a palette, and clicking a layout applies it.

IPC still exposes both sections, e.g. `theme menu` and `layout menu` open the
same drawer at the colour / layout section.

### Colours (hover previews, click commits)

Hovering a palette (or moving with the arrow keys) previews it live across the
shell; moving away or pressing `Esc` restores the committed palette. Click or
`Enter` commits it. Presets live in `palettes/palettes.json`:

- **sci-fi** — Violet Pulse, Ion Cyan, Jade Signal (dark, violet/cyan/mint)
- **Frutiger Aero** — Sky Glass, Lagoon, Lime Fresh (light, blue/green/teal)
- **Sakura** — Rose Milk, Plum Blossom, Peach Petal (light, pink/cream/coral)
- **custom** — pick `Dark`/`Light` and one of 12 accent hues; cards, chips,
  borders, lock screen, gloss and window borders are derived from it.

Applying a palette updates the whole shell, pushes
`general.col.active_border` / `inactive_border` and the group borders to
Hyprland, and regenerates `~/.config/kitty/palette.conf` (kitty reloads it
through `SIGUSR1`). State: `~/.local/state/mydots/palette.json`.

### Layouts (hover previews the real thing)

Hovering a top-bar option switches the real bar live; hovering a launcher,
power menu or card option opens the real overlay in a non-interactive preview
behind the drawer. Moving away restores the committed layout, clicking commits.

| Part | Options |
|---|---|
| top bar | **Pill islands** (separate pills + morph panels), **Glass band** (one glossy bar + dropdowns), **Notch** (three hanging segments — left, centre, right are all notches), **Unified band** (`scoop`: one continuous Waybar-style bar with left / centre / right sections; its dropdown cards hang flush below and flare smoothly out of the bar through the shared `AttachedPanel` shoulders — no square junction and no inward-cut scoops; `notch` cards fall back to ordinary convex rounding because their bar is segmented) |
| launcher | **Radial dial**, **Grid** (4×4), **Vertical list** |
| power menu | **Tiles**, **Orbs**, **List** |
| clipboard / keys | **Solid card**, **Glass card**, **Petal card** |

The radial-dial launcher has no card: the dial floats on a themed scrim (the
overlay itself). State: `~/.local/state/mydots/layouts.json`.

IPC:
`qs -c mydots ipc call theme menu | toggle | dismiss | state | next | prev |
set <id> | custom <dark|light> <#rrggbb> | current | list` and
`qs -c mydots ipc call layout menu | toggle | dismiss | state |
set <bar|launcher|power|menu> <id> | bar <id> | launcher <id> |
power <id> | menus <id> | preset <scifi|aero|sakura> |
preview <part> <id> | unpreview | list`.

Old theme files are migrated once: `~/.local/state/mydots/theme` maps onto the
matching palette and layout preset.

## Motion

Every overlay surface runs an explicit, interruptible lifecycle
(`hidden → opening → open → closing → hidden`) driven by `core/SurfaceState.qml`;
re-opening mid-close reverses from the current progress, and stale completions
are ignored. `core/SurfaceHost.qml` swaps launcher / power / menu variants only
after the outgoing surface finishes closing, and the bar waits for a closing
dropdown before swapping too. Notification cards animate out from their own
lifecycle and collapse their row so the stack reflows smoothly.

Timing and curves live in `core/Motion.qml` (`fast`, `normal`, `slow`, `card`,
`slide`, `overlay`, `morph`, plus hover / debounce timings and enter / exit /
soft / overshoot easings). Durations bound to these tokens snap to zero when
reduced motion is requested:

```bash
MYDOTS_REDUCED_MOTION=1 qs -c mydots
```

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
