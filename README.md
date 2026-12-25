# mydots

Hyprland + **Quickshell** rice. One Quickshell config provides the bar,
launcher, window switcher, power menu, lock screen, clipboard picker, keybind
sheet and notification daemon. Look and feel has two independent axes:

- **colour palette** — presets grouped as sci-fi / Frutiger Aero / Sakura, plus
  a custom base+accent palette. Colours drive the shell, the Hyprland window
  borders and kitty.
- **layout** — which launcher and power menu you use. Clipboard/keybinds use
  one fixed right-side folio drawer. Any palette works with any layout.

Both live in one drawer, `Super + U` (U for UI): rest on a colour for a short
dwell and it previews live; resting on a layout option previews the real
launcher / power menu. Sweeping across tiles does not flicker. The `Super + A`
launchers are the only surfaces with **no dialog background** — apps, stickers
and readout chips float directly over the wallpaper. Other overlays (the
`Super + U` drawer, power menu and clipboard folio) keep the dark card /
dimmed backdrop design.

Pressing a launcher/clipboard/keys/shell-menu shortcut again while its surface
is open closes it.

The compositor side (animations, workspaces, keybinds, rules) is plain
Hyprland Lua.

Everything here is hand-written config. Package themes and app defaults are
not vendored — install them from the list below.

## Stack

| Layer | Who does it | Where |
|---|---|---|
| Compositor | Hyprland (animations, workspaces, binds, rules) | `.config/hypr/hyprland.lua` |
| Shell | Quickshell: bar, launcher, power, lock, menus, notifications | `.config/quickshell/mydots/` |
| Shell data | small Python helpers (stats, bluetooth, cava, openrouter, opencode, wallpapers) | `.config/quickshell/mydots/scripts/` |
| Idle / night light | `hypridle`, `hyprsunset` | `.config/hypr/` |
| Wallpaper | `awww` | `share/mydots/bin/wallpaper-start.sh` |
| Clipboard | own history in `mydots.db` + `wl-clipboard` + `wl-clip-persist` | `.config/quickshell/mydots/scripts/state.py` |
| Terminal | kitty | `.config/kitty/` |
| Shell (zsh) | zsh + starship | `.config/zsh/` |

## Requirements

```bash
# Hyprland + shell
sudo pacman -S --needed hyprland xdg-desktop-portal-hyprland xdg-desktop-portal-gtk \
  quickshell hypridle hyprsunset awww \
  wl-clipboard wl-clip-persist grim slurp satty brightnessctl \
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

## State

All durable shell state lives in **one SQLite database**:
`~/.local/state/mydots/mydots.db` (`scripts/state.py`). It has two tables.

Table `kv` stores one JSON value per shell setting:

| Key | Contents |
|---|---|
| `layouts` | bar / launcher / power / menu variants |
| `palette` | colour palette id + custom base/accent |
| `system` | mouse/touchpad sensitivity, scroll factor, switches |
| `shell_menu` | last chosen Super+U tab |
| `wallpaper` | wallpaper folder + path + picker style |
| `launcher_usage` | app launch counts |
| `caffeine` | caffeine mode boolean |
| `cava` | optional visualiser overrides |

Table `clipboard` stores clipboard history (text + images) in the same DB:
`id`, `ts`, `kind` (`text`/`image`), `mime`, `size`, `sha256` (unique),
`text` or `blob`, `width`, `height`. Entries are deduplicated by SHA-256 — copying
the same content again only bumps `ts` — and pruned to **300 entries / 30 days /
100 MiB** by default (override with `MYDOTS_CLIP_MAX_ENTRIES`,
`MYDOTS_CLIP_MAX_AGE_DAYS`, `MYDOTS_CLIP_MAX_BYTES`).

`scripts/state.py get <key>` / `set <key> <json>` / `delete <key>` /
`keys` / `migrate` is the CLI used by QML and the Python helpers for settings,
and `state.py clipboard list | store [text|image] | get <id> | copy <id> |
delete <id> | clear | prune | import-cliphist` manages clipboard history. Legacy
per-file state is imported automatically on first access and the old files are
removed; an existing `cliphist` history can be imported once with
`clipboard import-cliphist` (then `~/.cache/cliphist` is no longer used).

Not part of state: **config** stays in the repo under `~/.config/quickshell/mydots`
(plus `~/.config/hypr`, `~/.config/kitty`), **assets/scripts** in
`~/.local/share/mydots`, **cache** in `~/.cache/mydots` (wallpaper thumbnails,
clipboard previews — disposable), **pids** in `$XDG_RUNTIME_DIR/mydots/pids`,
and `session.log` in `~/.local/state/mydots/`. External apps keep their own
stores (`~/.local/state/opencode/`, `~/.config/kitty/palette.conf` generated
from the palette, and Hyprland's `hyprland.lua`).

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
| `Super + Shift + W` | wallpaper picker |

## Repo layout

```
home/.config/hypr/                 Hyprland Lua config, hypridle, hyprsunset
home/.config/quickshell/mydots/
    shell.qml                      entry point: loads the bar + launcher + power + menu
    core/                          shared tokens, palette/layout/wallpaper-style state, stats, shell surfaces
        Theme.qml Motion.qml Colorway.qml ShellLayout.qml WallpaperStyle.qml
        SystemStats.qml Panels.qml SurfaceState.qml SurfaceHost.qml Preview.qml
        LockScreen.qml ShellMenu.qml Notifications.qml NotificationCard.qml
        SystemSettings.qml ShellSystemTab.qml SliderRow.qml ToggleChip.qml
    palettes/palettes.json         colour presets (sci-fi / aero / sakura families)
    layouts/bars/scoop/            self-contained top bar family: Bar, BarSpace, Host,
                                   BandSlot, BandDrop, BlobBackdrop, BlobPhysics,
                                   WallpaperPanel, wallpaper/ (plug-in styles + README),
                                   shaders/, widgets/, panels/
    layouts/launchers/             dial · grid · list
    layouts/power/                 tiles · orb · list
    layouts/menus/folio/           fixed right-side glass clipboard + keybind drawer
    scripts/                       data helpers (python); state.py = single SQLite state store
    data/keybinds.txt              keybind sheet source
home/.config/zsh/                  zsh bootstrap, aliases, functions
home/.config/kitty/                terminal
home/.local/bin/                   user scripts (shot, hypr-opacity, music-viz…)
home/.local/share/mydots/          session scripts + wallpaper
```

## Shell menu

`Super + U` opens the classic dark-card drawer (dimmed backdrop + opaque card)
from the left edge, top-aligned with the tiled windows below the bar
(`ShellLayout.windowTop`, 52 logical px). The card has two tabs: **Custom**
(first, and the default) and **System**. Clicking the tab pill or pressing
`Tab` / `Shift+Tab` slides between them: the active pill and both page columns
share one 280 ms eased slide (instant under reduced motion) while the card
height eases to the active page. The last chosen tab is remembered in
the shared state store (`shell_menu` key in `~/.local/state/mydots/mydots.db`),
so `Super + U` reopens that tab until you switch again. `Esc` closes the
drawer; pressing `Super + U` again closes it too.

### System tab

Live controls — every slider applies immediately, no commit step:

- **Display** — screen brightness (`brightnessctl`, 1–100%) and keyboard
  backlight (`asus::kbd_backlight`: Off / Low / Med / High on this laptop; the
  row hides when no `*kbd_backlight` LED is present).
- **Sound** — output volume + mute and microphone volume + mute (`wpctl`;
  muted rows light the mute chip in red).
- **Pointer** — mouse speed (`input:sensitivity`, shown as `(1 + value)×`,
  default 1.30×), touchpad speed (per-device `device:<touchpad>:sensitivity`,
  shown as `(1 + value)×`), touchpad scroll factor
  (`input:touchpad:scroll_factor`, 0.2–3.0×), and **Natural scroll** /
  **Tap to click** switches. Touchpad rows are hidden when no touchpad is
  detected.

Sliders support click, drag and wheel; hardware writes are throttled so
dragging does not spawn a process per pixel. Pointer settings are persisted to
the `system` key in `~/.local/state/mydots/mydots.db` and pushed to the
running compositor with
`hyprctl eval` (`hl.config(...)` for global sensitivity + touchpad options,
`hl.device(...)` for the per-device touchpad override) on shell start and on
every change. Hardware values stay owned by `brightnessctl` / `wpctl` and are
polled by `SystemStats` (`scripts/qs-stats.py` also reads the keyboard LED).
IPC:

```bash
qs -c mydots ipc call theme menu|system|tab <system|custom>|state
# theme menu opens the remembered tab; theme system jumps to System
qs -c mydots ipc call system state
qs -c mydots ipc call system mouse 0.35        # touchpad, scroll likewise
qs -c mydots ipc call system brightness 80    # kbd 0..3, volume / mic 0..100
qs -c mydots ipc call system mute             # micmute, natural true|false, tap true|false
```

The **Custom** tab holds the rest of the drawer: **COLOURS**, **TOP BAR**,
**LAUNCHER**, **POWER MENU** and **WALLPAPER**
(scroll with the wheel if the screen is short). `Esc` closes, `1`–`9`
quick-pick a palette, clicking a layout applies it, and clicking a wallpaper
tile switches the picker style live (same state as the picker's style buttons
and `S`).

The top bar is a full-screen overlay so its SDF blob can host dropdowns, which
means it cannot reserve space itself; an invisible 1×1 `BarSpace` layer surface
holds a 42 px top exclusive zone, so Hyprland tiles windows below the bar
instead of letting the bar cover their top edge. Monitor `reserved` reports
`[0, 42, 0, 0]`, and tiled windows begin at y = 52 (42 bar reserve + 8
`gaps_out` + 2 border). The bar band is **square/flat** (`barRadius: 0` in
`BlobBackdrop`) — no rounded bottom corners; open dropdown panels still get
their own rounded panel fillet. The OpenRouter pill is hidden/removed from the
top bar (the OpenCode pill remains).

IPC can open straight to a page: `theme menu` opens the remembered tab,
`theme system` opens System, `theme tab custom` slides to Custom (Custom is
first, System second), `layout menu` opens the remembered Custom tab scrolled
to the layout section. Wallpaper style can be driven with
`qs -c mydots ipc call wallpaper style louver` / `current`.

### Colours (rest-to-preview, click commits)

Resting the pointer on a palette tile for ~380 ms previews it live across the
shell; moving away (after a short grace period) or pressing `Esc` restores the
committed palette. Sweeping across tiles only previews the one you settle on.
Arrow keys preview immediately. Click or `Enter` commits it. Presets live in
`palettes/palettes.json`:

- **sci-fi** — Violet Pulse, Ion Cyan, Jade Signal (dark, violet/cyan/mint)
- **Frutiger Aero** — Sky Glass, Lagoon, Lime Fresh (light, blue/green/teal)
- **Sakura** — Rose Milk, Plum Blossom, Peach Petal (light, pink/cream/coral)
- **custom** — pick `Dark`/`Light` and one of 12 accent hues; cards, chips,
  borders, lock screen, gloss and window borders are derived from it.

Applying a palette updates the whole shell, pushes
`general.col.active_border` / `inactive_border` and the group borders to
Hyprland, and regenerates `~/.config/kitty/palette.conf` (kitty reloads it
through `SIGUSR1`). State: `palette` key in `~/.local/state/mydots/mydots.db`.

### Layouts (rest-to-preview the real thing)

Resting on a launcher or power menu option for ~380 ms opens the real
overlay in a non-interactive preview behind the drawer. Moving away restores
the committed layout, clicking commits. The top bar is a single self-contained
variant: **Unified band** (`layouts/bars/scoop`) — one continuous Waybar-style
band with left / centre / right sections. The bar and its dropdowns share one
full-screen layer window and one SDF blob background (`BlobBackdrop`): the
open panel is smooth-min unioned into the bar underside, with a single border
and shadow, while `BandDrop` hides/slides the panel behind the bar and
`BlobPhysics` adds the velocity spring deformation. Switching directly from
one open dropdown to another hands the same blob over Caelestia-popout-style:
its rect travels along the bar and morphs from the outgoing panel's geometry
to the incoming panel's, with old content fading out while new content fades
in inside the travelling shape. The bar, its slots, its widgets, its shader
and all detail panels live inside that folder so another bar variant can be
copied from it and own its own panels.

| Part | Options |
|---|---|
| top bar | **Unified band** (`scoop`) |
| launcher | **Radial dial** (`dial`), **Sticker grid** (`grid`), **Petal rolodex** (`list`) |
| power menu | **Tiles**, **Orbs**, **List** |
| clipboard / keys | fixed **Folio dock** (`folio`, right-edge glass drawer) |

The three launchers are deliberately different shapes while sharing search,
`Tab` apps/windows mode, usage sorting and keyboard navigation
(`Super + A` / `Super + Tab`):

**No dialog background**: the launchers use no scrim and no enclosing card /
glass sheet — icons, stickers, cards and readout chips float directly over the
wallpaper, with a dark glass shadow only on the interactive pieces themselves.

- **Radial dial** (`layouts/launchers/dial`) — a floating ring of glass icon
  tiles around a central readout made of small dark-glass chips (icon tile,
  name pill, subtitle pill, `↵ launch` chip). 46 px icons (1.5× the old
  30 px), the centre icon is the same 46 px, and the selected tile scales
  gently (1.10×). Arrow keys / `PageUp` / `PageDown` rotate the ring; hovering
  an icon only highlights and lifts it (the ring never spins under the cursor),
  and clicking any icon launches it directly.
- **Sticker grid** (`layouts/launchers/grid`) — a 4×4 **sticker sheet** floating
  on the wallpaper: each app is a tilted washi sticker with tape, gloss cap and
  shadow; every name has its own dark-glass pill (accent when selected), and
  the search field + selected-app/footer strip are separate floating pills.
  Hovering straightens/lifts the sticker; the selected one gets an accent halo
  and tinted border; the info pill shows description and usage count. Arrows
  move by 1 / 4, `Tab` switches to windows.
- **Petal rolodex** (`layouts/launchers/list`) — a vertical focus wheel of
  floating cards: the selected app expands into a full petal card at the centre
  (62 px icon, description, usage and `↵ launch` pill) with an accent spine,
  while neighbours above/below shrink and fade along the arc as dark-glass
  cards with shadows. Search and footer hints are floating pills. It wraps
  around like a rolodex; arrows / `PageUp` / `PageDown` or the mouse wheel turn
  it, hovering a neighbour only highlights it and clicking launches that row
  directly.

State: `layouts` key in `~/.local/state/mydots/mydots.db`. Old `menu` values
(`solid`/`glass`/`petal`) migrate automatically to `folio`.

### Clipboard + keybinds (Folio dock)

`Super + V` (`qs -c mydots ipc call clipboard open`) opens the single fixed
**Folio** drawer from the **right edge** — it slides in from the right below the
bar, full height minus margins, as a glass card over the dimmed backdrop
(clicking outside or `Esc` closes). There are no more solid/glass/petal
variants.

- **Capture**: `session-start.sh` runs two watchers —
  `wl-paste --type text --watch python3 …/scripts/state.py clipboard store text`
  and `--type image … store image` — plus `wl-clip-persist` to keep the
  clipboard alive. Each payload is stored in `mydots.db` (`clipboard` table),
  deduplicated by SHA-256, and capped at 300 entries / 30 days / 100 MiB.
- **Search + history**: entries come from `state.py clipboard list`; typing
  filters, ↑/↓/PgUp/PgDn select, clicking or `↵` runs
  `state.py clipboard copy <id>` (which pipes to `wl-copy` with the right MIME
  type for text or `image/png|jpeg|webp|gif…` for images) and closes the
  drawer. **Mouse hover does nothing** — it never selects, highlights or
  changes the preview; selection only moves with the keyboard (or a click,
  which copies immediately).
- **Inline image thumbnails**: image rows in the list show a real 96px
  thumbnail decoded lazily (`state.py clipboard get <id> | magick - -thumbnail
  '96x96>' -strip png:…`) into `~/.cache/mydots/clipboard/thumbs/`, so image
  clips are recognizable directly in the list without selecting them.
- **Live preview pane**: the right side shows the selected clip. Text is
  fetched with `state.py clipboard get <id>` and shown scrollable; image clips
  are written to a per-clip file under `~/.cache/mydots/clipboard/` and rendered
  with aspect-fit, with a header like `PNG · 405 × 601 · 60 KiB`. Previews are
  debounced ~80 ms and stale decodes are ignored; old preview and thumbnail
  files are pruned after 30 min.
- **Keybind sheet**: `Super + /` (`keys open`) uses the same right-side drawer
  with the keybind list filling the full width (searchable; no preview pane).

### Wallpaper panel

The wall icon in the bar, `Super + Shift + W`, or
`qs -c mydots ipc call panels toggle wallpaper` opens the wallpaper picker:
overlay styles (**Fan**, **Louver**, **Mobile**) float as a transparent
full-screen overlay, while **Strip** is a full-width square-cornered bottom
sheet floating a small gap above the bottom edge.

The selector is pluggable (`layouts/bars/scoop/wallpaper/` — see its
`README.md` for the style contract). Four styles ship now, switchable with the
top-right style buttons, the WALLPAPER tiles in the `Super + U` shell menu, or
`S` (persisted in the `wallpaper` key of `mydots.db`):

- **Fan** (default) — a dense hand-fan of large, slightly rounded cards
  floating directly over the desktop with no sheet background and no hand.
  Cards pivot near the bottom centre and overlap tightly along an upper arc
  (~132°, the lower half stays hidden), dealt up from the bottom edge. The
  selected card sits at the top, upright, raised and scaled up while the rest
  form a tight fan around it. Clicking a card brings it to the top; circular
  endless selection through a faded seam at the edges.
- **Louver** — a row of tall rounded slats showing wide readable slices with
  a breathing gap; the selected slat opens like a venetian shutter to the full
  portrait card while the rest stay closed on a fixed baseline (no lift, no
  vertical bounce on switch); slat width is capped so the row fits the screen.
- **Mobile** — landscape prints hang from thin cords on a horizontal rail like
  a hanging mobile; the selected print hangs lowest at centre, the rest rise,
  shrink and overlap outwards with a slight outward tilt and swing on
  selection. Horizontal gaps between prints are slightly irregular (0.9–1.1×
  the base gap, fixed per session). Cords drop out of the rail on open with a
  stagger.
- **Strip** — a bottom sheet with an endless horizontal row of touching
  slanted parallelogram cards with the selected card scaled and centred.

In every style `←`/`→` or the mouse wheel moves the selection only; pressing
`Return`/`Enter` applies the selected wallpaper with `awww` (and saves it).
`Esc` or clicking above the sheet closes it.

Card images come from a thumbnail cache (`~/.cache/mydots/wallpapers/`, built
once per file in parallel by `wallpapers.py list`, refreshed at shell startup
and invalidated by mtime/size). Portrait thumbnails are 504×700 with rounded
corners baked in (Fan, Louver), landscape Mobile thumbnails are 560×360 with
rounded corners baked in, and Strip thumbnails are 440×280, so opening the
picker never decodes the multi-megapixel originals and needs no per-card mask
effect.

The source folder defaults to `~/Documents/Wallpapers`. The small folder
control in the top-right corner (or `F`) opens a folder browser (`↑`/Up,
`Home`, directory list, **Use this folder**) to pick another folder. The
chosen folder, wallpaper path and style are saved to
the `wallpaper` key in `~/.local/state/mydots/mydots.db` (via
`scripts/wallpapers.py` + `scripts/state.py`); `wallpaper-start.sh` reads that
state at login and restores the selected wallpaper (falling back to the bundled
wallpaper if missing).

### OpenCode panel

The OpenCode pill (`󰘦 $today · $month`; OpenRouter is hidden from the bar) polls
`scripts/opencode-panel.py` every 120 s and opens this bar family's dropdown
panel on click/hover. It combines the Console API usage export (`GET
/console/api/v2/usage/export?range=90d`, Bearer
`OPENCODE_CONSOLE_API_KEY` — must be exported in the environment Quickshell
starts in) with the local OpenCode service limits endpoint from
`~/.local/state/opencode/service.json` (Basic auth). The panel shows today /
month / 30-day spend, Go allowance meters, budgets, top models and a 7-day UTC
bar chart; missing sections are hidden. Errors never expose the key and fall
back to `󰘦 N/A`.

IPC:
`qs -c mydots ipc call theme menu | toggle | dismiss | state | next | prev |
set <id> | custom <dark|light> <#rrggbb> | current | list` and
`qs -c mydots ipc call layout menu | toggle | dismiss | state |
set <bar|launcher|power|menu> <id> | bar <id> | launcher <id> |
power <id> | menus <id> | preset <scifi|aero|sakura> |
preview <part> <id> | unpreview | list` (`menu` is fixed to `folio`; old
values fall back to it). Clipboard/keys are driven with
`qs -c mydots ipc call clipboard open|close` and `keys open|close`.

Old theme/state files are migrated once by `scripts/state.py`: the legacy
`layouts.json`, `palette.json`, `system.json`, `shell-menu.json`,
`wallpaper.json`, `launcher-usage.json` and `~/.local/state/caffeine_enabled`
are imported into `mydots.db` and removed; the obsolete `theme` marker is
deleted once a palette exists. Old `cliphist` history is imported once with
`state.py clipboard import-cliphist`; `cliphist` is no longer a dependency.

## Motion

Every overlay surface runs an explicit, interruptible lifecycle
(`hidden → opening → open → closing → hidden`) driven by `core/SurfaceState.qml`;
re-opening mid-close reverses from the current progress, and stale completions
are ignored. `core/SurfaceHost.qml` swaps launcher / power variants (and hosts
the single clipboard folio) only after the outgoing surface finishes closing,
and the bar waits for a closing dropdown before swapping too. Notification
cards animate out from their own
lifecycle and collapse their row so the stack reflows smoothly.

Timing and curves live in `core/Motion.qml` (`fast`, `normal`, `slow`, `card`,
`slide`, `overlay`, `morph`, `spatial`, plus hover / preview dwell timings and
enter / exit / soft / overshoot easings). The scoop bar follows Caelestia's
blob implementation: `BlobBackdrop` runs a compiled fragment shader
(`shaders/blob.frag` → `shaders/blob.frag.qsb`) with circular smooth-min
between the bar and up to two panel rects, Caelestia corner-fill, one border
and one soft shadow; `BandDrop` uses Caelestia's dashboard wrapper reveal
(opaque blob slides down from behind the bar while content fades, 500 ms
expressive spatial cubic-bezier `0.38, 1.21, 0.22, 1`). For a direct
panel → panel switch, `Panels` hands the blob from the outgoing drop to the
incoming one: the incoming rect starts at the outgoing panel's current
geometry and morphs x/y/width/height to its own target with the same spatial
curve (Caelestia's single `popoutBg` travelling between status popouts), while
the old content fades in place and the new content fades in clipped to the
travelling blob. `BlobPhysics` copies BlobRect's 200/16 velocity spring
(symmetric stretch around the motion axis, applied to both shader rect and
content). Rebuild the shader with `qsb --glsl
"300es,330" -o blob.frag.qsb blob.frag` if `blob.frag` changes. Durations bound
to these tokens snap to zero when reduced motion is requested:

```bash
MYDOTS_REDUCED_MOTION=1 qs -c mydots
```

## Notes

- `LockScreen.qml` authenticates through PAM (`login`). Emergency unlock:
  `qs -c mydots ipc call lock deactivate`, or kill Quickshell.
- The bar and menus are driven over IPC, e.g.
  `qs -c mydots ipc call launcher apps`. Pressing the same shortcut again
  (`Super + A`, `Super + Tab`, `Super + V`, `Super + /`, `Super + U`,
  `Ctrl + Alt + Delete`) while that surface is open closes it.
- `Super + V` opens the right-edge Folio clipboard drawer with decoded text
  previews and real image previews (PNG/JPEG/WebP/GIF); `Super + /` shares the
  same drawer for the keybind sheet. History lives in the `clipboard` table of
  `~/.local/state/mydots/mydots.db`; rendered preview/thumbnail files live in
  `~/.cache/mydots/clipboard/` (pruned after 30 min).
- Launcher layouts are keyed by `dial`, `grid`, `list`;
  `qs -c mydots ipc call layout set launcher <id>` switches them live and
  `launcher apps` / `launcher windows` / `launcher state` drive the launcher.
  `Super + Tab` toggles apps ↔ windows; in the rolodex, the wheel scrolls the
  selection and wraps; in the dial, hover never rotates the ring.
- Hovering a bar slot opens its detail panel; moving away closes it. The same
  panels are available from IPC as `system`, `clock`, `media`, `network`,
  `power`, `caffeine`, `workspaces`, `bluetooth`, `quick`, `tray` (OpenRouter
  is no longer shown on the bar or mounted as a dropdown). Clicking a slot
  keeps its own action (power cycles the profile, caffeine toggles, media
  play/pause, bluetooth opens blueman).
- `qs -c mydots ipc call panels toggle system` (or `clock`, `media`, `network`,
  `power`, `caffeine`, `workspaces`, `bluetooth`, `quick`, `tray`) opens one
  directly; `panels close` folds it. Only one panel is open at a time.
- System tab pointer settings are stored under the `system` key in
  `~/.local/state/mydots/mydots.db` (mouse / touchpad sensitivity, touchpad
  scroll factor, natural scroll, tap to click). Hardware changes are not
  duplicated in state: `brightnessctl` and `wpctl` are the source of truth.
- When restarting Quickshell by hand, launch it from the Hyprland session (or
  keep `QT_QPA_PLATFORMTHEME=qt6ct`, `XDG_DATA_HOME` and `XDG_DATA_DIRS` in the
  environment) so Qt keeps using the `Tela-circle-dracula` icon theme and
  `Quickshell.iconPath()` does not fall back to the magenta placeholder icons.

## License

GPL-3.0, see `LICENSE`.
