-- ============================================================================
-- Hyprland 0.57 Lua config
-- Animations, workspaces, keybinds, rules and layer/window rules.
-- All colours, paths, monitor modes and app rules are hardcoded below.
-- ============================================================================

local HOME = assert(os.getenv("HOME"), "HOME is not set")
local CONF = os.getenv("MYDOTS_CONFIG")
    or os.getenv("XDG_CONFIG_HOME")
    or (HOME .. "/.config")
local XDG_DATA = os.getenv("XDG_DATA_HOME") or (HOME .. "/.local/share")
local DATA = os.getenv("MYDOTS_DATA") or (XDG_DATA .. "/mydots")
local XDG_STATE = os.getenv("XDG_STATE_HOME") or (HOME .. "/.local/state")
local STATE = os.getenv("MYDOTS_STATE") or (XDG_STATE .. "/mydots")
local BIN = DATA .. "/bin"
local imePopupOpen = false

-- ----------------------------------------------------------------------------
-- Environment
-- ----------------------------------------------------------------------------
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")
hl.env("QT_AUTO_SCREEN_SCALE_FACTOR", "1")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
hl.env("MOZ_ENABLE_WAYLAND", "1")
hl.env("GDK_SCALE", "1")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
hl.env("XCURSOR_THEME", "Gruvbox-Retro")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("KITTY_CONFIG_DIRECTORY", CONF .. "/kitty")
hl.env("MYDOTS_CONFIG", CONF)
hl.env("MYDOTS_DATA", DATA)
hl.env("MYDOTS_STATE", STATE)
hl.env("XDG_DATA_DIRS", DATA .. ":" .. (os.getenv("XDG_DATA_DIRS") or "/usr/local/share:/usr/share"))
hl.env("PATH", (os.getenv("PATH") or "") .. ":" .. BIN)

-- ----------------------------------------------------------------------------
-- Monitors (ASUS ROG Zephyrus G14 2022, 16:10 internal panel)
-- eDP-2: 2560x1600 @ 120 Hz, scale 1.3333334 -> 1920x1200 logical
-- DP-3 / HDMI-A-1 are kept exactly as nwg-displays last wrote them.
-- ----------------------------------------------------------------------------
hl.monitor({
  output = "eDP-2",
  mode = "2560x1600@120.0",
  position = "0x0",
  scale = 1.3333334,
  vrr = 0,
})
hl.monitor({
  output = "DP-3",
  mode = "1024x768@60.0",
  position = "0x1200",
  scale = 1,
  vrr = 0,
})
hl.monitor({
  output = "HDMI-A-1",
  mode = "1440x900@59.89",
  position = "1920x0",
  scale = 1.0,
  vrr = 0,
})
-- Fallback for any other output. In parallel-test mode the nested output is
-- forced to scale 1 so the preview bar is not doubled in size.
local fallback_scale = "auto"
if os.getenv("MYDOTS_TEST") == "1" then
  -- Nested test output used to inherit scale 2 from the host, which made the
  -- whole preview (bar, fonts, padding) look zoomed. Default to 1; override
  -- with MYDOTS_TEST_SCALE if you want a larger/smaller preview UI.
  fallback_scale = tonumber(os.getenv("MYDOTS_TEST_SCALE")) or 1
end
hl.monitor({
  output = "",
  mode = "preferred",
  position = "auto",
  scale = fallback_scale,
})

-- ----------------------------------------------------------------------------
-- Core look & feel (live values captured with hyprctl getoption)
-- ----------------------------------------------------------------------------
hl.config({
  general = {
    border_size = 2,
    gaps_in = 3,
    gaps_out = 8,
    layout = "dwindle",
    resize_on_border = true,
    allow_tearing = false,
    col = {
      active_border = { colors = { "rgba(ca9ee6ff)", "rgba(f2d5cfff)" }, angle = 45 },
      inactive_border = { colors = { "rgba(b7bdf8cc)", "rgba(6e738dcc)" }, angle = 45 },
    },
    snap = {
      border_overlap = true,
      enabled = true,
      monitor_gap = 1,
      respect_gaps = true,
      window_gap = 1,
    },
  },

  decoration = {
    rounding = 10,
    active_opacity = 0.90,
    inactive_opacity = 0.75,
    fullscreen_opacity = 1.0,
    dim_special = 0.3,
    -- User override from the live session: blur is OFF, shadow is OFF.
    blur = {
      enabled = false,
      size = 6,
      passes = 3,
      new_optimizations = true,
      xray = false,
      ignore_opacity = true,
      special = true,
    },
    shadow = {
      enabled = false,
      range = 4,
      render_power = 3,
    },
  },

  input = {
    accel_profile = "flat",
    numlock_by_default = true,
    kb_layout = "us",
    kb_variant = "",
    follow_mouse = 1,
    mouse_refocus = true,
    touchpad = {
      natural_scroll = true,
      tap_to_click = true,
      disable_while_typing = true,
      scroll_factor = 1.0,
    },
  },

  dwindle = {
    preserve_split = true,
  },

  master = {
    new_status = "master",
  },

  misc = {
    vrr = 0,
    disable_hyprland_logo = true,
    disable_splash_rendering = true,
    force_default_wallpaper = 0,
    anr_missed_pings = 5,
    allow_session_lock_restore = true,
    font_family = "Cantarell",
    background_color = "rgba(2D2363f2)",
    focus_on_activate = false,
  },

  xwayland = {
    force_zero_scaling = true,
  },

  group = {
    groupbar = {
      enabled = true,
      gradients = true,
      render_titles = true,
      font_weight_inactive = "normal",
      font_weight_active = "semibold",
      font_size = 10,
      font_family = "Cantarell",
      blur = true,
      text_color = "rgba(EEEFEFee)",
      text_color_inactive = "rgba(FFFFFFee)",
      col = {
        active = { colors = { "rgba(b84888f2)" }, angle = 45 },
        inactive = { colors = { "rgba(2d2363f2)" }, angle = 45 },
        locked_active = { colors = { "rgba(7b3577f2)" }, angle = 45 },
        locked_inactive = { colors = { "rgba(f0769af2)" }, angle = 45 },
      },
    },
    col = {
      border_active = { colors = { "rgba(ca9ee6ff)", "rgba(f2d5cfff)" }, angle = 45 },
      border_inactive = { colors = { "rgba(b7bdf8cc)", "rgba(6e738dcc)" }, angle = 45 },
      border_locked_active = { colors = { "rgba(ca9ee6ff)", "rgba(f2d5cfff)" }, angle = 45 },
      border_locked_inactive = { colors = { "rgba(b7bdf8cc)", "rgba(6e738dcc)" }, angle = 45 },
    },
  },
})

-- Three-finger vertical touchpad swipe switches workspaces.
hl.gesture({
  fingers = 3,
  direction = "vertical",
  action = "workspace",
})

-- ----------------------------------------------------------------------------
-- Animations
-- ----------------------------------------------------------------------------
hl.curve("default", { type = "bezier", points = { { 0.12, 0.92 }, { 0.08, 1.0 } } })
hl.curve("wind", { type = "bezier", points = { { 0.12, 0.92 }, { 0.08, 1.0 } } })
hl.curve("overshot", { type = "bezier", points = { { 0.18, 0.95 }, { 0.22, 1.03 } } })
hl.curve("liner", { type = "bezier", points = { { 1, 1 }, { 1, 1 } } })

hl.animation({ leaf = "layersIn", enabled = true, speed = 4, bezier = "default", style = "popin" })
hl.animation({ leaf = "layersOut", enabled = true, speed = 4, bezier = "default", style = "popin" })
hl.animation({ leaf = "fadeLayersIn", enabled = true, speed = 7, bezier = "default" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 7, bezier = "default" })
hl.animation({ leaf = "workspacesIn", enabled = true, speed = 5, bezier = "overshot", style = "slidevert" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 5, bezier = "overshot", style = "slidevert" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 5, bezier = "overshot", style = "slidevert" })
hl.animation({ leaf = "specialWorkspaceIn", enabled = true, speed = 5, bezier = "overshot", style = "slidevert" })
hl.animation({ leaf = "specialWorkspaceOut", enabled = true, speed = 5, bezier = "overshot", style = "slidevert" })
hl.animation({ leaf = "windows", enabled = true, speed = 5, bezier = "wind", style = "popin 60%" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 6, bezier = "overshot", style = "popin 60%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 4, bezier = "overshot", style = "popin 60%" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 4, bezier = "overshot", style = "slide" })
hl.animation({ leaf = "layers", enabled = true, speed = 4, bezier = "default", style = "popin" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 7, bezier = "default" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 7, bezier = "default" })
hl.animation({ leaf = "fadeSwitch", enabled = true, speed = 7, bezier = "default" })
hl.animation({ leaf = "fadeShadow", enabled = true, speed = 7, bezier = "default" })
hl.animation({ leaf = "fadeDim", enabled = true, speed = 7, bezier = "default" })
hl.animation({ leaf = "fadeLayers", enabled = true, speed = 7, bezier = "default" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 5, bezier = "overshot", style = "slidevert" })
hl.animation({ leaf = "border", enabled = true, speed = 1, bezier = "liner" })
hl.animation({ leaf = "borderangle", enabled = true, speed = 24, bezier = "liner", style = "loop" })
-- Keep these off.
hl.animation({ leaf = "shadowangle", enabled = false, speed = 1, bezier = "default" })
hl.animation({ leaf = "glowangle", enabled = false, speed = 1, bezier = "default" })

-- ----------------------------------------------------------------------------
-- Layer rules
-- ----------------------------------------------------------------------------
hl.layer_rule({
  name = "static_layer_blur",
  match = { namespace = "^(quickshell)$" },
  blur = true,
})
hl.layer_rule({
  name = "static_layer_ignore_alpha",
  match = { namespace = "^(quickshell)$" },
  ignore_alpha = 0,
})
hl.layer_rule({
  name = "static_layer_no_anim",
  no_anim = true,
  match = { namespace = "^selection$" },
})

-- ----------------------------------------------------------------------------
-- Window rules
-- ----------------------------------------------------------------------------
-- Nautilus is intentionally NOT in the floating class list; it tiles like
-- a normal file manager.
local floating_class = "^(Bitwarden|org\\.keepassxc\\.KeePassXC|hyprland-share-picker|blueman-manager|pavucontrol-qt|com\\.gabm\\.satty|vlc|qt6ct|qt[56]ct|nwg-(look|displays)|org\\.pulseaudio\\.pavucontrol|nm-(applet|connection-editor)|hyprpolkitagent|console-dropdown|.*dialog.*|[Xx]dg-desktop-portal-gtk|org\\.freedesktop\\.impl\\.portal\\.desktop\\.(hyprland|gtk))$"
local floating_title = "^(Choose Files|Save As|Confirm to replace files|File Operation Progress|Open|Authentication Required|Add Folder to Workspace|File Upload.*|Choose wallpaper.*|Library.*|.*dialog.*|Open File|Volume Control|Save As.*)$"
local pinned_title = "^([Pp]icture[-\\s]?[Ii]n[-\\s]?[Pp]icture(.*))$"
local modal_class = "^(pinentry-.*)$"
local modal_title = "^(Choose Files|Open File|Save As.*|File Operation Progress|Authentication Required|File Upload.*)$"
local modal_initial_title = "^(Open File|Save As.*)$"

hl.window_rule({
  name = "static_filemanagers_fullscreen",
  match = { class = "^(.*pcmanfm-qt.*)$|^(.*nemo.*)$|.*Nautilus.*" },
  opaque = true,
  float = false,
})

hl.window_rule({
  name = "static_floating_class",
  match = { class = floating_class },
  float = true,
})

hl.window_rule({
  name = "static_floating_title",
  match = { title = floating_title },
  float = true,
})

hl.window_rule({
  name = "static_pin",
  match = { title = pinned_title },
  float = true,
  move = "(monitor_w*0.73) (monitor_h*0.72)",
  size = "(monitor_w*0.25) (monitor_h*0.25)",
  pin = true,
})

hl.window_rule({
  name = "static_modals",
  match = {
    class = modal_class,
    title = modal_title,
    initial_title = modal_initial_title,
    modal = true,
  },
  float = true,
  center = true,
  pin = true,
})

hl.window_rule({
  name = "static_xwayland_video_bridge",
  match = { class = "xwaylandvideobridge" },
  no_initial_focus = true,
  no_focus = true,
  no_anim = true,
  no_blur = true,
  no_follow_mouse = true,
  max_size = { 1, 1 },
  opacity = 0.0,
  float = true,
  workspace = "special:xwayland_video_bridge silent",
})

-- Per-application opacity rules (live user config)
local opacity_rules = {
  { name = "kitty", class = "kitty", opacity = "1.00 override 1.00 override 1.00 override" },
  { name = "vivaldi-stable", class = "vivaldi-stable", opacity = "1.00 override 1.00 override 1.00 override" },
  { name = "com.microsoft.VSCode", class = "com.microsoft.VSCode", opacity = "0.92 override 0.92 override 0.92 override" },
  { name = "discord", class = "discord", opacity = "1.00 override 1.00 override 1.00 override" },
  { name = "antigravity", class = "antigravity", opacity = "0.94 override 0.94 override 0.94 override" },
  { name = "firefox", class = "firefox", opacity = "1.00 override 1.00 override 1.00 override" },
  { name = "google-chrome", class = "google-chrome", opacity = "1.00 override 1.00 override 1.00 override" },
  { name = "vlc", class = "vlc", opacity = "1.00 override 1.00 override 1.00 override" },
  { name = "rog-control-center", class = "org.opengamingcollective.rog-control-center", opacity = "1.00 override 1.00 override 1.00 override" },
  { name = "Neon Stickman 2D", class = "Neon Stickman 2D", opacity = "1.00 override 1.00 override 1.00 override" },
  { name = "Godot", class = "Godot", opacity = "1.00 override 1.00 override 1.00 override" },
  { name = "aquamarine", class = "aquamarine", opacity = "1.00 override 1.00 override 1.00 override" },
}
for _, r in ipairs(opacity_rules) do
  hl.window_rule({
    name = "opacity-" .. r.name,
    match = { class = r.class },
    opacity = r.opacity,
  })
end

-- ----------------------------------------------------------------------------
-- User additions ported from the live 2026-12-19 session
-- (music-viz, Quickshell morph panel)
-- ----------------------------------------------------------------------------

-- App navigation: same effect as the mouse side buttons.
hl.bind("ALT + LEFT", hl.dsp.send_shortcut({ mods = "ALT", key = "LEFT" }), { description = "[Navigation] back" })
hl.bind("ALT + RIGHT", hl.dsp.send_shortcut({ mods = "ALT", key = "RIGHT" }), { description = "[Navigation] forward" })
hl.bind("ALT + A", hl.dsp.send_shortcut({ mods = "ALT", key = "LEFT" }), { description = "[Navigation] back (alt)" })
hl.bind("ALT + S", hl.dsp.send_shortcut({ mods = "ALT", key = "RIGHT" }), { description = "[Navigation] forward (alt)" })

-- Mouse side buttons are left to applications (browser back / forward).

-- music-viz: music visualizer HUD slides down under the bar.
-- Not autostarted: it used to pop open on every media playback.
-- Press SUPER + SHIFT + M to open it manually.
hl.bind("SUPER + SHIFT + M", hl.dsp.exec_cmd(HOME .. "/.local/bin/music-viz toggle"), {
  description = "[Utilities|Media] music visualizer",
})

-- Let music-viz animate its own layer surface.
hl.layer_rule({
  name = "music_viz_noanim",
  match = { namespace = "music-viz" },
  no_anim = true,
})

-- Quickshell morph panel animates itself in QML.
hl.layer_rule({
  name = "quickshell_morph_no_anim",
  match = { namespace = "^quickshell-morph$" },
  no_anim = true,
})

-- Launcher / clipboard / power menu draw their own overlay + card animation;
-- keep Hyprland from popin-scaling the whole layer surface (and its overlay).
hl.layer_rule({
  name = "quickshell_menus_no_anim",
  match = { namespace = "^(quickshell-launcher|quickshell-menu|quickshell-power|quickshell-theme|quickshell-layout)$" },
  no_anim = true,
})

-- ----------------------------------------------------------------------------
-- Helper functions for binds
-- ----------------------------------------------------------------------------
local function cycle_fullscreen()
  local win = hl.get_active_window()
  if not win then
    return
  end
  local current = tonumber(win.fullscreen) or 0
  local next_state = (current + 1) % 3
  hl.dispatch(hl.dsp.window.fullscreen_state({
    internal = next_state,
    client = next_state,
    window = win,
  }))
end

local function move_window(dir, pix)
  local lut = { l = { -1, 0 }, r = { 1, 0 }, u = { 0, -1 }, d = { 0, 1 } }
  local m = lut[dir]
  return function()
    local win = hl.get_active_window()
    if not win then
      return
    end
    local args
    if win.floating then
      args = { x = m[1] * pix, y = m[2] * pix, relative = true }
    else
      args = { direction = dir }
    end
    hl.dispatch(hl.dsp.window.move(args))
  end
end

local function toggle_pin()
  local win = hl.get_active_window()
  if not win then
    return
  end
  if win.pinned then
    hl.dispatch(hl.dsp.window.float({ action = "toggle" }))
    return
  end
  if not win.floating then
    hl.dispatch(hl.dsp.window.float({ action = "toggle" }))
  end
  hl.dispatch(hl.dsp.window.pin())
end

local MOD = "SUPER"

-- ----------------------------------------------------------------------------
-- Binds
-- ----------------------------------------------------------------------------
hl.bind(MOD .. " + Return", hl.dsp.exec_cmd("kitty"), { description = "[Launcher|Apps] terminal emulator" })
hl.bind(MOD .. " + E", hl.dsp.exec_cmd("nautilus --new-window"), { description = "[Launcher|Apps] file explorer" })
hl.bind(MOD .. " + B", hl.dsp.exec_cmd("vivaldi"), { description = "[Launcher|Apps] browser" })
hl.bind(MOD .. " + C", hl.dsp.exec_cmd("code"), { description = "[Launcher|Apps] text editor" })
hl.bind("CTRL + SHIFT + ESCAPE", hl.dsp.exec_cmd("kitty -e btop"), { description = "[Launcher|Apps] system monitor" })

hl.bind(MOD .. " + Q", hl.dsp.window.close(), { description = "[Window Management] close focused window" })
hl.bind("ALT + F4", hl.dsp.window.close(), { description = "[Window Management] close focused window" })
hl.bind(MOD .. " + ALT + F4", hl.dsp.window.kill(), { description = "[Window Management] kill focused window" })
hl.bind(MOD .. " + Delete", hl.dsp.exit(), { description = "[Window Management] exit Hyprland session" })
hl.bind(MOD .. " + W", hl.dsp.window.float({ action = "toggle" }), { description = "[Window Management] toggle float" })
hl.bind(MOD .. " + G", hl.dsp.group.toggle(), { description = "[Window Management] toggle group" })
hl.bind("ALT + P", hl.dsp.window.pseudo(), { description = "[Window Management] toggle pseudotiling" })
hl.bind("SHIFT + F11", cycle_fullscreen, { description = "[Window Management] cycle fullscreen" })
hl.bind(MOD .. " + SHIFT + F", toggle_pin, { description = "[Window Management] toggle pin" })
hl.bind("CTRL + ALT + DELETE", hl.dsp.exec_cmd("qs -c mydots ipc call power toggle"), { description = "[Window Management] logout menu" })
hl.bind(MOD .. " + L", hl.dsp.exec_cmd("qs -c mydots ipc call lock activate"), { description = "[Window Management] lock session" })
hl.bind(MOD .. " + CTRL + H", hl.dsp.group.prev(), { description = "[Group] previous group" })
hl.bind(MOD .. " + CTRL + L", hl.dsp.group.next(), { description = "[Group] next group" })

hl.bind(MOD .. " + Left", function()
    if imePopupOpen then
        hl.dispatch(hl.dsp.exec_cmd("bash " .. BIN .. "/ime-toggle.sh prev"))
    else
        hl.dispatch(hl.dsp.focus({ direction = "left" }))
    end
end, { description = "[Focus] left" })
hl.bind(MOD .. " + Right", function()
    if imePopupOpen then
        hl.dispatch(hl.dsp.exec_cmd("bash " .. BIN .. "/ime-toggle.sh next"))
    else
        hl.dispatch(hl.dsp.focus({ direction = "right" }))
    end
end, { description = "[Focus] right" })
hl.bind(MOD .. " + Up", function()
    if imePopupOpen then
        hl.dispatch(hl.dsp.exec_cmd("bash " .. BIN .. "/ime-toggle.sh prev"))
    else
        hl.dispatch(hl.dsp.focus({ direction = "up" }))
    end
end, { description = "[Focus] up" })
hl.bind(MOD .. " + Down", function()
    if imePopupOpen then
        hl.dispatch(hl.dsp.exec_cmd("bash " .. BIN .. "/ime-toggle.sh next"))
    else
        hl.dispatch(hl.dsp.focus({ direction = "down" }))
    end
end, { description = "[Focus] down" })

hl.bind(MOD .. " + SHIFT + RIGHT", hl.dsp.window.resize({ x = 30, y = 0, relative = true }), { description = "[Resize] right", repeating = true })
hl.bind(MOD .. " + SHIFT + LEFT", hl.dsp.window.resize({ x = -30, y = 0, relative = true }), { description = "[Resize] left", repeating = true })
hl.bind(MOD .. " + SHIFT + UP", hl.dsp.window.resize({ x = 0, y = -30, relative = true }), { description = "[Resize] up", repeating = true })
hl.bind(MOD .. " + SHIFT + DOWN", hl.dsp.window.resize({ x = 0, y = 30, relative = true }), { description = "[Resize] down", repeating = true })

hl.bind(MOD .. " + SHIFT + CONTROL + LEFT", move_window("l", 30), { description = "[Move active window] left", repeating = true })
hl.bind(MOD .. " + SHIFT + CONTROL + RIGHT", move_window("r", 30), { description = "[Move active window] right", repeating = true })
hl.bind(MOD .. " + SHIFT + CONTROL + UP", move_window("u", 30), { description = "[Move active window] up", repeating = true })
hl.bind(MOD .. " + SHIFT + CONTROL + DOWN", move_window("d", 30), { description = "[Move active window] down", repeating = true })

hl.bind(MOD .. " + mouse:272", hl.dsp.window.drag(), { description = "[Mouse] drag window", mouse = true })
hl.bind(MOD .. " + mouse:273", hl.dsp.window.resize(), { description = "[Mouse] resize window", mouse = true })
hl.bind(MOD .. " + Z", hl.dsp.window.drag(), { description = "[Mouse] hold to move window", mouse = true })
hl.bind(MOD .. " + X", hl.dsp.window.resize(), { description = "[Mouse] hold to resize window", mouse = true })

hl.bind(MOD .. " + J", hl.dsp.layout("togglesplit"), { description = "[Layout] toggle split" })

-- Launchers (Quickshell launcher: app finder + window switcher)
hl.bind(MOD .. " + A", hl.dsp.exec_cmd("qs -c mydots ipc call launcher apps"), { description = "[Launcher] application finder" })
hl.bind(MOD .. " + TAB", hl.dsp.exec_cmd("qs -c mydots ipc call launcher windows"), { description = "[Launcher] window switcher" })
hl.bind(MOD .. " + SHIFT + E", hl.dsp.exec_cmd("nautilus --new-window"), { description = "[Launcher] file manager" })
hl.bind(MOD .. " + slash", hl.dsp.exec_cmd("qs -c mydots ipc call keys open"), { description = "[Launcher] keybinding hint" })
hl.bind(MOD .. " + V", hl.dsp.exec_cmd("qs -c mydots ipc call clipboard open"), { description = "[Launcher] clipboard history" })
hl.bind(MOD .. " + SHIFT + V", hl.dsp.exec_cmd("qs -c mydots ipc call clipboard open"), { description = "[Launcher] clipboard manager" })
hl.bind(MOD .. " + N", hl.dsp.exec_cmd("qs -c mydots ipc call notifications history"), { description = "[Launcher] notification history" })
hl.bind(MOD .. " + M", hl.dsp.exec_cmd("qs -c mydots ipc call mail toggle"), { description = "[Launcher] mail panel" })
hl.bind(MOD .. " + SHIFT + C", hl.dsp.exec_cmd("qs -c mydots ipc call cursor toggle"), { description = "[Launcher] cursor panel" })
hl.bind(MOD .. " + U", hl.dsp.exec_cmd("qs -c mydots ipc call theme menu"), { description = "[Theme] shell menu (UI: color + appearance)" })
hl.bind(MOD .. " + SHIFT + W", hl.dsp.exec_cmd("qs -c mydots ipc call panels toggle wallpaper"), { description = "[Launcher] wallpaper picker" })
hl.bind(MOD .. " + T", hl.dsp.exec_cmd("kitty"), { description = "[Launcher|Apps] terminal emulator (alt)" })

-- Hardware keys (direct wpctl / brightnessctl / playerctl)
hl.bind("F10", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { description = "[Audio] mute output", locked = true })
hl.bind("F11", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), { description = "[Audio] volume down", locked = true, repeating = true })
hl.bind("F12", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+"), { description = "[Audio] volume up", locked = true, repeating = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { description = "[Audio] mute output", locked = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { description = "[Audio] mute microphone", locked = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), { description = "[Audio] volume down", locked = true, repeating = true })
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+"), { description = "[Audio] volume up", locked = true, repeating = true })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { description = "[Media] play/pause", locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { description = "[Media] play/pause", locked = true })
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { description = "[Media] next", locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { description = "[Media] previous", locked = true })
hl.bind(MOD .. " + CONTROL + M", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { description = "[Audio] mute output" })
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl set 5%+"), { description = "[Brightness] up", locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 5%-"), { description = "[Brightness] down", locked = true, repeating = true })

hl.bind(MOD .. " + K", hl.dsp.exec_cmd("hyprctl switchxkblayout all next"), { description = "[Utilities] switch keyboard layout", locked = true })
-- IME mode picker: keep open while Super is held, hide on Super release.
hl.timer(function()
    if imePopupOpen and not (hl.is_key_down("Super_L") or hl.is_key_down("Super_R")) then
        imePopupOpen = false
        hl.dispatch(hl.dsp.exec_cmd("qs -c mydots ipc call ime hide"))
    end
end, { timeout = 25, type = "repeat" })
hl.bind(MOD .. " + SPACE", function()
    imePopupOpen = true
    hl.dispatch(hl.dsp.exec_cmd("bash " .. BIN .. "/ime-toggle.sh"))
end, { description = "[Input] toggle fcitx5 input method", locked = true })

-- Screenshots / colour picker: grim + slurp + satty
hl.bind(MOD .. " + SHIFT + P", hl.dsp.exec_cmd("hyprpicker -an"), { description = "[Utilities] colour picker", locked = true })
hl.bind(MOD .. " + P", hl.dsp.exec_cmd("bash " .. BIN .. "/screenshot.sh snip"), { description = "[Utilities] partial screenshot", locked = true })
hl.bind(MOD .. " + CONTROL + P", hl.dsp.exec_cmd("bash " .. BIN .. "/screenshot.sh freeze"), { description = "[Utilities] freeze and snip", locked = true })
hl.bind(MOD .. " + ALT + P", hl.dsp.exec_cmd("bash " .. BIN .. "/screenshot.sh monitor"), { description = "[Utilities] screenshot monitor", locked = true })
hl.bind("Print", hl.dsp.exec_cmd("bash " .. BIN .. "/screenshot.sh full"), { description = "[Utilities] screenshot all monitors", locked = true })

-- Window opacity editor (operates on THIS static file only)
hl.bind(MOD .. " + EQUAL", hl.dsp.exec_cmd("bash " .. BIN .. "/hypr-opacity up"), { description = "[Opacity] increase active window" })
hl.bind(MOD .. " + MINUS", hl.dsp.exec_cmd("bash " .. BIN .. "/hypr-opacity down"), { description = "[Opacity] decrease active window" })
hl.bind(MOD .. " + BACKSPACE", hl.dsp.exec_cmd("bash " .. BIN .. "/hypr-opacity reset"), { description = "[Opacity] reset active window" })

-- Workspaces 1-10
local kp = {
  [1] = { "KP_1", "KP_End" },
  [2] = { "KP_2", "KP_Down" },
  [3] = { "KP_3", "KP_Next" },
  [4] = { "KP_4", "KP_Left" },
  [5] = { "KP_5", "KP_Begin" },
  [6] = { "KP_6", "KP_Right" },
  [7] = { "KP_7", "KP_Home" },
  [8] = { "KP_8", "KP_Up" },
  [9] = { "KP_9", "KP_Prior" },
  [10] = { "KP_0", "KP_Insert" },
}

for i = 1, 10 do
  hl.bind(MOD .. " + " .. ((i == 10) and 0 or i), hl.dsp.focus({ workspace = i }), { description = "[Workspaces] go to " .. i })
end
for i = 1, 10 do
  for _, key in ipairs(kp[i]) do
    hl.bind(MOD .. " + " .. key, hl.dsp.focus({ workspace = tostring(i + 10) }), { description = "[Workspaces] go to " .. (i + 10) })
  end
end
hl.bind(MOD .. " + CONTROL + RIGHT", hl.dsp.focus({ workspace = "r+1" }), { description = "[Workspaces] next relative" })
hl.bind(MOD .. " + CONTROL + LEFT", hl.dsp.focus({ workspace = "r-1" }), { description = "[Workspaces] previous relative" })
hl.bind(MOD .. " + CONTROL + DOWN", hl.dsp.focus({ workspace = "empty" }), { description = "[Workspaces] nearest empty" })

for i = 1, 10 do
  hl.bind(MOD .. " + SHIFT + " .. ((i == 10) and 0 or i), hl.dsp.window.move({ workspace = i }), { description = "[Workspaces] move window to " .. i })
end
for i = 1, 10 do
  for _, key in ipairs(kp[i]) do
    hl.bind(MOD .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = tostring(i + 10) }), { description = "[Workspaces] move window to " .. (i + 10) })
  end
end
hl.bind(MOD .. " + CONTROL + ALT + RIGHT", hl.dsp.window.move({ workspace = "r+1" }), { description = "[Workspaces] move window next" })
hl.bind(MOD .. " + CONTROL + ALT + LEFT", hl.dsp.window.move({ workspace = "r-1" }), { description = "[Workspaces] move window previous" })

hl.bind(MOD .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }), { description = "[Workspaces] next with mouse" })
hl.bind(MOD .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }), { description = "[Workspaces] previous with mouse" })

hl.bind(MOD .. " + S", hl.dsp.workspace.toggle_special(), { description = "[Special] toggle scratchpad" })
hl.bind(MOD .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special" }), { description = "[Special] move window to scratchpad" })
hl.bind(MOD .. " + ALT + S", hl.dsp.window.move({ workspace = "special", follow = false }), { description = "[Special] move window silently" })

for i = 1, 10 do
  hl.bind(MOD .. " + ALT + " .. ((i == 10) and 0 or i), hl.dsp.window.move({ workspace = i, follow = false }), { description = "[Workspaces] move window silently to " .. i })
end

-- ----------------------------------------------------------------------------
-- Test-only safe keymap.
-- The live compositor still owns every SUPER/ALT combo, so normal binds cannot
-- be tested from inside a nested preview (the host consumes them first).
-- In test mode, SUPER+SHIFT+F12 enters a submap that uses UNMODIFIED keys;
-- plain keys are not bound by the live config, so they reach the nested session.
-- Each action exits the submap immediately so normal typing is not affected.
-- ----------------------------------------------------------------------------
if os.getenv("MYDOTS_TEST") == "1" then
  local function test_exec(cmd)
    return function()
      hl.dispatch(hl.dsp.exec_cmd(cmd))
      hl.dispatch(hl.dsp.submap("reset"))
    end
  end

  hl.bind("SUPER + SHIFT + F12", hl.dsp.submap("ricetest"), {
    description = "[Preview test] enter safe keys (unmodified keys)",
  })

  hl.define_submap("ricetest", function()
    hl.bind("t", test_exec("kitty"), { description = "[Preview test] kitty" })
    hl.bind("a", test_exec("qs -c mydots ipc call launcher apps"), { description = "[Preview test] app launcher" })
    hl.bind("w", test_exec("qs -c mydots ipc call launcher windows"), { description = "[Preview test] window switcher" })
    hl.bind("v", test_exec("qs -c mydots ipc call clipboard open"), { description = "[Preview test] clipboard" })
    hl.bind("k", test_exec("qs -c mydots ipc call keys open"), { description = "[Preview test] keybind sheet" })
    hl.bind("n", test_exec("notify-send 'Static rice' 'Test notification from preview'"), { description = "[Preview test] notification" })
    hl.bind("d", test_exec("nautilus --new-window"), { description = "[Preview test] nautilus" })
    hl.bind("b", test_exec("firefox"), { description = "[Preview test] firefox" })
    hl.bind("c", test_exec("code"), { description = "[Preview test] code" })
    hl.bind("m", test_exec("kitty -e btop"), { description = "[Preview test] btop" })
    hl.bind("p", test_exec("bash " .. BIN .. "/screenshot.sh snip"), { description = "[Preview test] screenshot region" })
    hl.bind("s", test_exec("bash " .. BIN .. "/screenshot.sh full"), { description = "[Preview test] screenshot full" })
    hl.bind("o", test_exec("bash " .. BIN .. "/hypr-opacity up"), { description = "[Preview test] opacity up" })
    hl.bind("i", test_exec("bash " .. BIN .. "/hypr-opacity down"), { description = "[Preview test] opacity down" })
    hl.bind("r", test_exec("bash " .. BIN .. "/hypr-opacity reset"), { description = "[Preview test] opacity reset" })
    hl.bind("l", test_exec("qs -c mydots ipc call lock activate"), { description = "[Preview test] lock preview only" })
    hl.bind("e", test_exec("qs -c mydots ipc call power toggle"), { description = "[Preview test] test-safe logout menu" })
    hl.bind("x", function()
      hl.dispatch(hl.dsp.exit())
    end, { description = "[Preview test] exit preview" })
    hl.bind("escape", hl.dsp.submap("reset"), { description = "[Preview test] leave safe keys" })
    hl.bind("q", hl.dsp.submap("reset"), { description = "[Preview test] leave safe keys" })
  end)
end

-- ----------------------------------------------------------------------------
-- Session helpers
-- ----------------------------------------------------------------------------
hl.on("hyprland.start", function()
  hl.exec_cmd("bash " .. BIN .. "/session-start.sh")
end)

hl.on("hyprland.shutdown", function()
  hl.exec_cmd("bash " .. BIN .. "/session-stop.sh")
end)


hl.window_rule({
    name = "opacity-kitty",
    match = { class = "kitty" },
    opacity = "0.92 override 0.92 override 0.92 override",
})


hl.window_rule({
    name = "opacity-vivaldi-stable",
    match = { class = "vivaldi-stable" },
    opacity = "1.00 override 1.00 override 1.00 override",
})


hl.window_rule({
    name = "opacity-com.gabm.satty",
    match = { class = "com.gabm.satty" },
    opacity = "1.00 override 1.00 override 1.00 override",
})

-- mydots-cursor-options:start
hl.config({
  cursor = {
    hide_on_key_press = false,
    inactive_timeout = 0.0,
    enable_hyprcursor = true,
  },
})
-- mydots-cursor-options:end

-- Touchpad pointer acceleration: the global input:accel_profile is "flat"
-- (for the mouse), which makes the touchpad crawl even at max speed. Give the
-- touchpad its own adaptive curve; SystemSettings still overrides sensitivity.
hl.device({
  name = "asue120a:00-04f3:319b-touchpad",
  accel_profile = "adaptive",
})


hl.window_rule({
    name = "opacity-blueman-manager",
    match = { class = "blueman-manager" },
    opacity = "1.00 override 1.00 override 1.00 override",
})
