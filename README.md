# mydots

Hyprland + Quickshell desktop configuration.

Includes a top bar, launcher, window switcher, power menu, lock screen,
clipboard manager, keybind sheet, notification daemon with hidden popups and a
right-edge history drawer, wallpaper picker, and the `Super + U` settings panel.

## Components

- Hyprland config with Lua-based bindings and window rules.
- Quickshell bar with dropdown panels: system, clock, media, network, power,
  caffeine, workspaces, bluetooth, quick settings, ports, tray, and OpenCode
  usage. The left side holds specs/numbers, network, and OpenCode; workspaces
  sit in the centre; power mode, caffeine, media, notifications, mail, and
  the clock sit on the right.
- Right-side **Mail** drawer (like the clipboard drawer): merged recent mail
  from every Gmail account with search, account filters and a full message
  preview, OTP copy, mark read/unread, and open-in-Gmail.
- Right-side **Cursor** drawer (`Super + Shift + C`): global XCursor /
  Hyprcursor theme picker, size slider, live cursor playground, Hyprland
  cursor behaviour switches, and one-click import/conversion of Windows
  `.cur`/`.ani` cursor sets.
- Customizable data-driven top bar: multiple style variants in `bar.json`
  share the same widget set, with reorderable items, separators, fixed/flex
  spacers and optional centre-pinned items. `Super + U` → **Appearance**
  switches variants and style, or opens the drag-and-drop bar editor.
- Launchers: **Dial** and **Grid**.
- Power menus: **Tiles**, **Circles**, and **List**.
- `Super + U` panel with two tabs: **Color** and **Appearance**.
- Quick settings dropdown with display, keyboard backlight, sound, and pointer
  controls (the former System tab).
- Right-side drawers for clipboard history, the keybind sheet, and mail.
- Wallpaper picker with **Arc**, **Slats**, **Hanging**, and **Strip** styles.
- Lock screen using PAM; desktop notifications are stored in history without
  popups and shown in a right-edge drawer.
- Optional ASUS ROG Aura keyboard lighting controls through `asusctl`/`asusd`.

## Requirements

```bash
# Hyprland and shell
sudo pacman -S --needed hyprland xdg-desktop-portal-hyprland xdg-desktop-portal-gtk \
  quickshell hypridle hyprsunset awww \
  wl-clipboard wl-clip-persist grim slurp satty brightnessctl \
  pipewire pipewire-pulse wireplumber networkmanager bluez bluez-utils \
  power-profiles-daemon lm_sensors playerctl jq python imagemagick libnotify

# terminal and shell
sudo pacman -S --needed kitty zsh zsh-autosuggestions zsh-syntax-highlighting \
  zsh-completions starship eza bat zoxide fzf btop micro fastfetch

# fonts
sudo pacman -S --needed ttf-jetbrains-mono-nerd noto-fonts noto-fonts-emoji
```

If the packaged Quickshell is built against a different Qt version, use
`quickshell-git`.

Optional packages:

- `asusctl` — Aura keyboard lighting controls in the Color tab
- `cava` — audio visualiser
- `pacman-contrib` — update counter (`checkupdates`)
- `nautilus` — file manager bound to `Super + E`
- `ttf-nerd-fonts-symbols` — extra icons

## Install

```bash
git clone https://github.com/ayakase/mydots.git
cd mydots
./install.sh
```

The installer backs up existing files to
`~/.local/state/mydots-backups/`, then copies config to `~/.config/`,
shell env to `~/.zshenv`, and scripts/assets to `~/.local/share/mydots` and
`~/.local/bin`.

Log out and back in after installing. Hyprland starts Quickshell through
`hyprland.lua`.

Uninstall:

```bash
./uninstall.sh --yes
```

## Keybinds

The full list is in
`.config/quickshell/mydots/data/keybinds.txt` and in the keybind sheet
(`Super + /`).

| Key | Action |
|---|---|
| `Super + A` | app launcher |
| `Super + Tab` | window switcher |
| `Super + V` | clipboard history |
| `Super + N` | notification history |
| `Super + /` | keybind sheet |
| `Super + M` | mail drawer |
| `Super + Shift + C` | cursor settings drawer |
| `Super + U` | shell settings panel |
| `Super + Shift + U` | next shell settings tab (while open) |
| `Super + Shift + T` | edit the top bar layout |
| `Super + Shift + W` | wallpaper picker |
| `Super + Return` / `Super + T` | terminal |
| `Super + L` | lock screen |
| `Ctrl + Alt + Delete` | power menu |
| `Alt + Left` / `Alt + Right` | browser back / forward |
| `Super + W` | toggle floating window |
| 3-finger vertical swipe | previous / next workspace |

## Shell panel (`Super + U`)

- **Color**: palette presets, custom dark/light base with accent colour, and
  Aura keyboard lighting when available.
- **Appearance**: Panel overlay, top bar variants and style, bar editor,
  launcher, power menu, and wallpaper style.

Hardware and pointer controls (screen brightness, keyboard backlight, output
and microphone volume, mouse speed, touchpad speed/scroll, natural scroll, tap
to click) live in the top-bar **quick settings** dropdown.

Keyboard controls:

- `Tab` / `Shift + Tab`: next / previous section.
- `Shift + Super + U`: next tab.
- Arrows: move inside the focused section or adjust the focused control.
- `Enter`: apply or toggle.
- `Esc`: close. Clicking a tab works too.

## Top bar editor and `bar.json`

The top bar is one active variant at a time, rendered from
`~/.config/quickshell/mydots/bar.json`:

- `active` names the variant shown on the bar.
- `variants.<id>` holds a `label`, `style` (`height`, `edgeInset`, `spacing`,
  `sectionGap`, `panelRadius`) and flat ordered `items` list.
- Items are widgets from `WidgetRegistry.qml`, `separator`, or `spacer`
  (`flex: N` for weighted leftover space, or `width: N` for a fixed gap).
  Widgets can set `pin: "center"` to sit at the true screen centre, and
  `visible: false` to hide without removing them. Spacer flex and width are
  mutually exclusive.
- Dropdown panels are generated from the item list, so a widget added in a
  variant gets its own panel id automatically. Only the active variant
  instantiates widgets (no duplicate polling for hidden variants).

Open the editor with **`Super + Shift + T`** or from **`Super + U` →
Appearance → Edit bar layout…**:

- Edit mode edits the **real top bar in place** with no overlay copy and no
  placeholders: the bar stays exactly as it was (no animation), its widget
  hover/click actions are suspended, and transparent drag handles/highlights
  are laid over its items. The editor panel slides down from under the bar.
- Drag items directly along the top bar to reorder them, or drag from **Add
  items** in the panel up onto the bar to insert at a position. Click an item
  to inspect it: centre pin, visibility, spacer width/flex, move left/right,
  or remove. Drag an item down to **Drop to remove** near the panel header to
  delete it. Pinned items stay at the true screen centre and the rest split
  left/right; if the layout is wider than the screen the panel warns that
  items may clip.
- Manage variants with **New variant**, rename field, **Use** (make active)
  and ×; selecting a variant also makes it the active bar shown on top.
  Every drag-and-drop, add/remove, pin/visibility change and style slider
  updates the real bar draft live; `bar.json` is not touched until you commit.
- **Reset** restores the layout and positions from when the editor was opened
  (staying in edit mode); **Cancel**, `Esc` or clicking the dimmed backdrop
  restores the previous config and closes the editor without writing the
  file.
- **Apply** validates the draft, atomically writes `bar.json` through
  `scripts/bar-config.py`, closes the editor and leaves the bar on the
  applied layout.
- `Ctrl+Return` / `Ctrl+S` apply. Empty variants are rejected with an inline
  error (the live draft stays active so you can fix it). If the file is
  edited by hand, the file watcher reloads it automatically; an invalid edit
  keeps the last good config and reports the problem via `bar state`.

Useful IPC commands:

```bash
qs -c mydots ipc call bar state
qs -c mydots ipc call bar list
qs -c mydots ipc call bar variant compact
qs -c mydots ipc call bar variant main
qs -c mydots ipc call bar reload
qs -c mydots ipc call bar editor
qs -c mydots ipc call bar cancel
```

## Mail (Gmail IMAP)

A **Mail** pill (`󰇮`) on the bar shows the number of fresh (not yet viewed)
mails across all configured Gmail accounts; it turns yellow when one of them
contains an OTP code. Click the pill or press **`Super + M`** to open the
right-side mail drawer — the same wide, full-height surface as the clipboard
drawer, with a dim backdrop and keyboard focus:

- **Left pane**: recent inbox mail from every account merged into one list,
  grouped under **Today**, **Yesterday** and older date headings, with
  account filter chips (`All`, one per account), a search box (sender,
  subject, snippet, OTP), unread dots and an `OTP` tag. Click/arrows select;
  double-click or `Enter` opens the message in Gmail.
- **Right pane**: the selected mail's preview — account, sender, subject,
  date, action buttons and the cached plain-text body (scrollable). For mail
  with an OTP, a highlighted pill copies the code (`wl-copy`). `Mark read` /
  `Mark unread` updates Gmail via IMAP and the local badge; `Open in Gmail`
  launches the web message. Opening the drawer clears the fresh badge;
  unread counts stay.
- Keyboard: `↑`/`↓`/`PgUp`/`PgDn` select, `Enter` opens in Gmail, `Ctrl+R`
  toggles read/unread, `Esc` or clicking the backdrop closes.
- New mail is also appended to the notification history (`Super + N`), with
  OTP codes surfaced in the summary and marked critical.

Setup, per Gmail account:

1. Enable 2-Step Verification, then create an **App Password** (Google
   Account → Security → App passwords).
2. Enable IMAP in Gmail settings (Forwarding and POP/IMAP → Enable IMAP).
3. Put the credentials **outside the repo** in
   `~/.config/mydots/mail-accounts.json` with mode `600`:

```json
{
  "accounts": [
    {"email": "you@gmail.com", "password": "16charapppassword", "label": "Main"}
  ]
}
```

The shell starts `scripts/maild.py` automatically and stops it when the shell
exits. It keeps one IMAP IDLE connection per account, caches the latest
25–80 inbox messages per account in `mydots.db`, extracts OTP codes, pushes
new-mail notifications, and pings the bar through `mail event`. Because
Gmail can batch IMAP IDLE updates by ~20 s, maild uses short IDLE slices and
checks for new UIDs roughly every 5 s, so new mail shows up within a few
seconds of Gmail's INBOX updating — fine for OTP (which usually lives for
minutes). True 1–2 s push would require the Gmail API + Pub/Sub instead.

Useful commands:

```bash
python3 ~/.config/quickshell/mydots/scripts/mail.py summary
python3 ~/.config/quickshell/mydots/scripts/mail.py message <id>   # preview body
python3 ~/.config/quickshell/mydots/scripts/mail.py mark <id> seen
python3 ~/.config/quickshell/mydots/scripts/mail.py mark <id> unread
python3 ~/.config/quickshell/mydots/scripts/mail.py open <id>
python3 ~/.config/quickshell/mydots/scripts/maild.py   # run manually (debug)
qs -c mydots ipc call mail toggle                       # open/close drawer
qs -c mydots ipc call mail state
qs -c mydots ipc call mail refresh
```

Daemon log: `~/.local/state/mydots/maild.log`.

## Cursor settings (`Super + Shift + C`)

Opens a right-side drawer (same surface as Clipboard/Mail) for the global
cursor configuration — no per-app profiles:

- **Themes**: lists installed XCursor/Hyprcursor themes from
  `~/.local/share/icons`, `~/.icons` and `/usr/share/icons` (with badges for
  XC/HP and user/system source). Click a theme to apply it live and persist
  `XCURSOR_THEME`, `XCURSOR_SIZE` and `HYPRCURSOR_SIZE` in
  `~/.config/hypr/hyprland.lua`. **Reset** returns to `Bibata-Modern-Ice`
  at 24 px.
- **Preview playground**: hover or drag real test zones — text/I-beam, link
  pointer, move, wait, progress, crosshair, forbidden, resize edges/corners,
  and a draggable grab/grabbing pill — to see the active system cursor in
  context.
- **Size & behaviour**: size slider (16–64 px), hide cursor after inactivity
  (0 = off), hide while typing, and Hyprcursor enable toggle. Options are
  applied live via `hyprctl eval` and saved in a managed `hl.config` block in
  `hyprland.lua`.
- **Import Windows cursors**: pick a `.zip`, folder, or single `.cur`/`.ani`
  from `~/Downloads`, or paste a path. The set is converted in pure Python
  into `~/.local/share/icons/mydots-<name>/` (first frame for `.ani`; missing
  shapes inherit the active theme), mapped to XCursor shape names, and
  applied immediately. Imported themes are local only — not part of the repo.
  Check each cursor pack's license before use.

CLI equivalents (`scripts/cursor.py`):

```bash
python3 ~/.config/quickshell/mydots/scripts/cursor.py state
python3 ~/.config/quickshell/mydots/scripts/cursor.py set \
  '{"theme":"Sweet-cursors","size":28,"options":{"hide_on_key_press":false,"inactive_timeout":0,"enable_hyprcursor":true}}'
python3 ~/.config/quickshell/mydots/scripts/cursor.py reset
python3 ~/.config/quickshell/mydots/scripts/cursor.py sources
python3 ~/.config/quickshell/mydots/scripts/cursor.py import /path/to/cursors.zip
qs -c mydots ipc call cursor toggle
```

## Launchers, dock, and wallpaper

- `Super + A` opens the app launcher. `Super + Tab` opens the window switcher.
- `Super + V` opens the Dock clipboard drawer. Text and images are stored in
  `mydots.db`; click or press `Enter` on an entry to copy it, `Delete` moves
  the selected entry to trash, and `Ctrl + T` toggles the trash view. In the
  trash view, `Enter` restores an entry and `Delete` removes it permanently.
  Each row also has delete/restore/remove buttons, and the Empty button clears
  the trash. `Super + /` opens the keybind sheet in the same drawer.
- `Super + Shift + W` opens the wallpaper picker. Use the style buttons or
  `S` to switch styles, arrows or wheel to choose an image, `Enter` to apply,
  and `Esc` to close. `F` opens the folder picker. The wallpaper picker is not
  shown in the bar.
- Notification popups are hidden. The small rounded handle at the vertical
  centre of the right edge is hidden normally; it fades in and grows as the
  pointer enters the right third of the screen (up to 1.5× its resting hover
  size). Hover the handle or click the bell to slide in the full-height
  history drawer; it closes as soon as the pointer leaves the drawer. Press
  `Super + N` to open it from the keyboard; a keyboard-opened drawer stays open
  until closed explicitly. Click an entry to copy its text, X deletes one, and
  the clear button empties the history. Click outside or press `Esc` to close
  it.
- `Panel overlay` in Appearance toggles the dim backdrop used by standalone
  panels. Top-bar dropdown panels are separate and remain attached to the bar.

## Aura keyboard lighting

Available when `asusd` exposes a `xyz.ljones.Aura` D-Bus device. On a ROG
Zephyrus G14 GA402RJ this provides Static, Breathe, RainbowCycle,
RainbowWave, and Pulse modes for the single-zone RGB keyboard.

Aura controls live in the **Color** tab and use `scripts/aura.py` through
`asusctl`. Changing Aura mode or colour preserves the keyboard backlight level
set from the quick settings panel.

## State and files

Durable state is stored in `~/.local/state/mydots/mydots.db`:

- `kv`: `layouts`, `palette`, `system`, `shell_menu`, `overlay`, `wallpaper`,
  `launcher_usage`, `caffeine`, `cava`.
- `clipboard`: clipboard history and trash.
- `notifications`: notification history captured by the daemon.
- `mail_messages`: cached recent Gmail inbox mail, OTP codes and read/fresh
  state (`mail_accounts_state` holds per-account IMAP sync state).

Useful commands:

```bash
python3 ~/.config/quickshell/mydots/scripts/state.py get palette
python3 ~/.config/quickshell/mydots/scripts/state.py set palette '{"id":"green","custom":{"base":"dark","accent":"#c6a0f6"}}'
python3 ~/.config/quickshell/mydots/scripts/state.py keys
```

Runtime files:

- Config: `~/.config/{hypr,kitty,quickshell,zsh}`
- Mail accounts (private, not in the repo):
  `~/.config/mydots/mail-accounts.json` (`chmod 600`)
- Mail daemon log: `~/.local/state/mydots/maild.log`
- Scripts and session helpers: `~/.local/share/mydots`
- Cache: `~/.cache/mydots` (wallpaper and clipboard thumbnails)
- PIDs: `$XDG_RUNTIME_DIR/mydots/pids`
- Install backups: `~/.local/state/mydots-backups`

## Configuration

- Palettes: `.config/quickshell/mydots/palettes/palettes.json`
  (`violet`, `cyan`, `green`, `blue`, `teal`, `lime`, `pink`, `magenta`,
  `peach`, `custom`).
- Layout ids: `bar`, `dial` / `grid`, `tiles` / `circles` / `list`, `dock`.
- Top bar variants/style: `.config/quickshell/mydots/bar.json` (edited by the
  bar editor or by hand; helper `scripts/bar-config.py`).
- Wallpaper style ids: `arc`, `slats`, `hanging`, `strip`.
- Hyprland config: `.config/hypr/hyprland.lua`.
- Keybind sheet source: `.config/quickshell/mydots/data/keybinds.txt`.
- OpenCode panel: set `OPENCODE_CONSOLE_API_KEY` in the environment that starts
  Quickshell; local service limits are read from
  `~/.local/state/opencode/service.json`.

IPC examples:

```bash
qs -c mydots ipc call theme menu
qs -c mydots ipc call theme tab color
qs -c mydots ipc call theme state
qs -c mydots ipc call bar state
qs -c mydots ipc call bar variant compact
qs -c mydots ipc call bar editor
qs -c mydots ipc call layout list
qs -c mydots ipc call system state
qs -c mydots ipc call panels toggle quick
qs -c mydots ipc call notifications history
qs -c mydots ipc call wallpaper style slats
```

Reduced motion: `MYDOTS_REDUCED_MOTION=1 qs -c mydots`.

Restart Quickshell from the Hyprland session so it inherits the session
environment.

## Repository layout

```
home/.config/hypr/                 Hyprland, hypridle, hyprsunset config
home/.config/kitty/                kitty config and palette
home/.config/quickshell/mydots/
    shell.qml                      Quickshell entry point
    bar.json                       top bar variants, style and item order
    core/                          shared QML state, theme, shell surfaces
    layouts/bars/bar/              data-driven bar, dropdown panels, editor,
                                   wallpaper picker
    layouts/launchers/             dial, grid
    layouts/power/                 tiles, circles, list
    layouts/menus/dock/            clipboard and keybind drawer
    palettes/palettes.json         palette presets
    scripts/                       state.py, bar-config.py, stats, wallpaper,
                                   aura, helpers
    data/keybinds.txt              keybind sheet data
home/.config/zsh/                  zsh bootstrap, aliases, functions
home/.local/bin/                   user scripts
home/.local/share/mydots/          session scripts and wallpaper
```

## License

GPL-3.0, see `LICENSE`.
