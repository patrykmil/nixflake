local source = debug.getinfo(1, "S").source
local config_file = source:match("^@(.+)$")
if not config_file then
  error("could not resolve Hyprland config file path")
end

local config_dir = config_file:match("^(.*)/[^/]+$")
if not config_dir then
  error("could not resolve Hyprland config directory")
end

-- ========== DEFAULT PROGRAMS ==========

local terminal = "wezterm"
local browser = "brave"
local files = "luciole"

-- ========== AUTOSTART ==========
-- Host-specific extras (e.g. bright) live in the per-host file.

hl.on("hyprland.start", function()
  hl.exec_cmd("noctalia")
  hl.exec_cmd("hyprsunset")
  hl.exec_cmd("wallpaperSchedule")
end)

-- ========== INPUT ==========

hl.config({
  input = {
    kb_layout = "pl",
    numlock_by_default = true,
    follow_mouse = 1,
    sensitivity = -0.5,
    touchpad = { natural_scroll = false },
  },
})

-- ========== SENSITIVITY ==========

-- -- G403
-- hl.device({ name = "logitech-g403-1", sensitivity = -0.5 })

-- -- VXE R1 PRO MAX
-- hl.device({ name = "compx-vxe-nordicmouse-1k-dongle-1", sensitivity = -0.5 })
-- hl.device({ name = "compx-vxe-nordicmouse-1k-dongle-2", sensitivity = -0.5 })
-- hl.device({ name = "compx-vxe-nordicmouse-1k-dongle-3", sensitivity = -0.5 })
-- hl.device({ name = "compx-vxe-r1-pro-max-1", sensitivity = -0.5 })

-- -- VXE R1 S
-- hl.device({ name = "compx-vxe-r1-s-nk-1", sensitivity = -0.5 })
-- hl.device({ name = "compx-nk-mouse-nano-dongle-1", sensitivity = -0.5 })
-- hl.device({ name = "vxe-r1-s-bt-mouse", sensitivity = -0.5 })

-- Touchpad Dell stary - lt0
hl.device({ name = "dell09ed:00-27c6:01e0-touchpad", sensitivity = 0.1 })

-- Touchpad Dell nowy - lt1
hl.device({ name = "dell0b20:00-06cb:ce26-touchpad", sensitivity = 0.1 })

-- ========== NOCTALIA ==========
local noctalia_ok, noctalia = pcall(require, "noctalia")
if noctalia_ok and noctalia and noctalia.apply_theme then
  noctalia.apply_theme()
end

local function to_argb(rgb, fallback)
  local hex = type(rgb) == "string" and rgb:match("rgb%(([%x]+)%)")
  return hex and tonumber("0xff" .. hex) or fallback
end

local palette = (noctalia_ok and noctalia and noctalia.colors) or {}
local primary = to_argb(palette.primary, 0xffc39189)
local secondary = to_argb(palette.secondary, 0xffbaa278)

-- ========== NIX PLUGINS ==========
-- modules/plugins.nix writes nix-plugins.lua with absolute /nix/store paths
-- (home-manager's `hyprctl plugin load` line only lands in the ignored .conf).
local plugins_ok, plugins_error = pcall(require, "nix-plugins")
if not plugins_ok then
  print("[hyprland] Failed to load Nix plugins: " .. tostring(plugins_error))
end

local titlebar_tag = "nixflake-floating-titlebar"
local titlebar_height = 24
local titlebar = hl.plugin and hl.plugin.hyprbars
if titlebar then
  local titlebar_bg = palette.surface_container or palette.surface or "rgb(24283b)"
  local titlebar_inactive = palette.surface or palette.surface_container or "rgb(1a1b26)"
  local titlebar_fg = palette.on_surface or palette.foreground or "rgb(c0caf5)"
  local titlebar_buttons = {
    {
      icon = "×",
      shape = "close",
      action = [[hyprctl dispatch 'hl.dsp.window.close({ window = "address:%WINDOW%" })']],
    },
    {
      icon = "□",
      shape = "maximize",
      action = [[hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle", window = "address:%WINDOW%" })']],
    },
  }

  hl.config({
    plugin = {
      hyprbars = {
        enabled = true,
        workspace_tag = titlebar_tag,
        bar_height = titlebar_height,
        bar_color = titlebar_bg,
        bar_color_inactive = titlebar_inactive,
        col = { text = titlebar_fg, text_inactive = titlebar_fg },
        bar_text_font = "sans-serif",
        bar_text_size = 11,
        bar_text_weight = "medium",
        bar_text_align = "left",
        bar_title_enabled = true,
        bar_buttons_alignment = "right",
        bar_part_of_window = true,
        bar_precedence_over_border = true,
        bar_padding = 6,
        bar_button_padding = 2,
        button_rounding = 0,
        icon_on_hover = false,
        on_double_click = [[hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle", window = "address:%WINDOW%" })']],
      },
    },
  })

  hl.window_rule({ name = "windowrule-titlebar-tag", match = { class = ".*" }, tag = "+" .. titlebar_tag })
  hl.window_rule({
    name = "windowrule-titlebar-modal",
    match = { modal = true },
    ["hyprbars:no_bar"] = true,
  })
  hl.window_rule({
    name = "windowrule-titlebar-brave-csd",
    match = { class = "(?i).*brave.*" },
    ["hyprbars:no_bar"] = "csd",
  })

  for _, window in ipairs(hl.get_windows()) do
    hl.dispatch(hl.dsp.window.tag({ tag = "+" .. titlebar_tag, window = window }))
  end

  for _, button in ipairs(titlebar_buttons) do
    titlebar.add_button({
      bg_color = "rgba(00000000)",
      fg_color = titlebar_fg,
      size = 18,
      icon = button.icon,
      shape = button.shape,
      action = button.action,
    })
  end
else
  print("[hyprland] Hyprbars is unavailable; floating titlebars are disabled")
end

-- ========== MONITORS ==========

hl.monitor({ output = "DP-3", mode = "1920x1080@165", position = "0x0", scale = 1 })
hl.monitor({ output = "HDMI-A-1", disabled = true })
hl.monitor({ output = "HDMI-A-3", disabled = true })
hl.monitor({ output = "eDP-1", mode = "1920x1080@60", position = "0x0", scale = 1.2 })

-- ========== LOOK AND FEEL ==========

hl.config({
  general = {
    gaps_in = 5,
    gaps_out = 10,
    border_size = 2,
    resize_on_border = false,
    allow_tearing = false,
    layout = "master",
  },
  decoration = {
    rounding = 2,
    rounding_power = 3,
    active_opacity = 1.0,
    inactive_opacity = 1.0,
    shadow = { enabled = true, range = 4, render_power = 3 },
    blur = { enabled = false, size = 8, passes = 1, vibrancy = 0.1696 },
  },
})

-- ========== LAYOUTS ==========

hl.config({
  dwindle = { preserve_split = true, force_split = 2 },
  master = { new_status = "slave", new_on_active = "before" },
  scrolling = { column_width = 0.45, direction = "right" },
})

-- ========== ANIMATIONS ==========

hl.config({ animations = { enabled = true } })

hl.curve("easeOutQuint", { type = "bezier", points = { { 0.23, 1 }, { 0.32, 1 } } })
hl.curve("easeInOutCubic", { type = "bezier", points = { { 0.65, 0.05 }, { 0.36, 1 } } })
hl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.curve("almostLinear", { type = "bezier", points = { { 0.5, 0.5 }, { 0.75, 1.0 } } })
hl.curve("quick", { type = "bezier", points = { { 0.15, 0 }, { 0.1, 1 } } })

hl.animation({ leaf = "global", enabled = true, speed = 10, bezier = "default" })
hl.animation({ leaf = "border", enabled = true, speed = 5.39, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows", enabled = true, speed = 4.79, bezier = "easeOutQuint" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 4.1, bezier = "easeOutQuint", style = "popin 87%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.49, bezier = "linear", style = "popin 87%" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 1.73, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 1.46, bezier = "almostLinear" })
hl.animation({ leaf = "fade", enabled = true, speed = 3.03, bezier = "quick" })
hl.animation({ leaf = "layers", enabled = true, speed = 3.81, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn", enabled = true, speed = 4, bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut", enabled = true, speed = 1.5, bezier = "linear", style = "fade" })
hl.animation({ leaf = "fadeLayersIn", enabled = true, speed = 1.79, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 1.39, bezier = "almostLinear" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 1.94, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesIn", enabled = true, speed = 1.21, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 1.94, bezier = "almostLinear", style = "fade" })

-- ========== GESTURES ==========

hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
hl.gesture({ fingers = 3, direction = "swipe", mods = "SUPER", action = "move" })
hl.gesture({ fingers = 3, direction = "swipe", mods = "SUPER SHIFT", action = "resize" })

-- ========== APPLICATION KEYBINDINGS ==========

hl.config({
  binds = { allow_workspace_cycles = true, workspace_back_and_forth = true },
})

-- Launchers
hl.bind("SUPER + T", hl.dsp.exec_cmd(terminal))
hl.bind("SUPER + Y", hl.dsp.exec_cmd(terminal .. " start --class wezterm-float"))
hl.bind("SUPER + B", hl.dsp.exec_cmd(browser))
hl.bind("SUPER + E", hl.dsp.exec_cmd(files))
hl.bind("SUPER + N", hl.dsp.exec_cmd("noctalia msg bar-toggle"))
hl.bind("SUPER + R", hl.dsp.exec_cmd("vicinae toggle"))
hl.bind("SUPER + V", hl.dsp.exec_cmd("vicinae vicinae://launch/clipboard/history"))

-- Windows
hl.bind("SUPER + Q", hl.dsp.window.close())
-- Brave keeps the size it had while tiled, so remember it before floating.
hl.bind("SUPER + F", function()
  local w = hl.get_active_window()
  local keep = w and not w.floating and (w.class or ""):lower():find("brave", 1, true)
  local size, at = keep and w.size, keep and w.at
  hl.dispatch(hl.dsp.window.float())
  if size then
    hl.dispatch(hl.dsp.window.resize({ window = w, x = size.x, y = size.y }))
    hl.dispatch(hl.dsp.window.move({ window = w, x = at.x, y = at.y }))
  end
end)
hl.bind("SUPER + P", hl.dsp.window.pin())

-- Floating behavior lives in its module; tune its exported options here.
local floating = dofile(config_dir .. "/modules/floating.lua")
local floating_options = floating.options
local floating_actions = floating.configure({
  titlebar = titlebar,
  titlebar_height = titlebar_height,
  follow_mouse = floating_options.follow_mouse,
  edge_snap_distance = floating_options.edge_snap_distance,
  corner_snap_distance = floating_options.corner_snap_distance,
  snap_poll_interval_ms = floating_options.snap_poll_interval_ms,
})

-- Floating workspace bindings
hl.bind("SUPER + SHIFT + M", function() floating_actions.set_layout("master") end)
hl.bind("SUPER + SHIFT + D", function() floating_actions.set_layout("dwindle") end)
hl.bind("SUPER + SHIFT + S", function() floating_actions.set_layout("scrolling") end)
hl.bind("SUPER + SHIFT + CTRL + S", function() floating_actions.set_layout("scrolling_v") end)
hl.bind("SUPER + SHIFT + F", floating_actions.toggle_workspace_mode)

-- Focus
hl.bind("SUPER + left", hl.dsp.focus({ direction = "left" }))
hl.bind("SUPER + right", hl.dsp.focus({ direction = "right" }))
hl.bind("SUPER + up", hl.dsp.focus({ direction = "up" }))
hl.bind("SUPER + down", hl.dsp.focus({ direction = "down" }))
local function focus_scroll(horizontal_direction, vertical_direction)
  local direction = floating_actions.is_vertical_scrolling() and vertical_direction or horizontal_direction
  hl.dispatch(hl.dsp.focus({ direction = direction }))
end
hl.bind("ALT + mouse_down", function() focus_scroll("right", "down") end)
hl.bind("ALT + mouse_up", function() focus_scroll("left", "up") end)
hl.bind("ALT + CTRL + TAB", hl.dsp.window.cycle_next())

-- Workspaces 1-10 of the current group, move (SHIFT), silent move (CTRL+SHIFT).
for i = 1, 10 do
  local key = i % 10
  local number = i
  hl.bind("SUPER + " .. key, hl.dsp.exec_cmd("workgroups focus " .. number))
  hl.bind("SUPER + SHIFT + " .. key, hl.dsp.exec_cmd("workgroups move " .. number))
  hl.bind("SUPER + CTRL + SHIFT + " .. key, hl.dsp.exec_cmd("workgroups move-silent " .. number))
end
hl.bind("SUPER + mouse_down", hl.dsp.exec_cmd("workgroups focus-next"))
hl.bind("SUPER + mouse_up", hl.dsp.exec_cmd("workgroups focus-prev"))
hl.bind("SUPER + SHIFT + mouse_down", hl.dsp.exec_cmd("workgroups next"))
hl.bind("SUPER + SHIFT + mouse_up", hl.dsp.exec_cmd("workgroups prev"))
hl.bind("ALT + TAB", hl.dsp.focus({ workspace = "previous_per_monitor" }))
hl.bind("SUPER + CTRL + left", hl.dsp.exec_cmd("workgroups prev"))
hl.bind("SUPER + CTRL + right", hl.dsp.exec_cmd("workgroups next"))
hl.bind("SUPER + G", hl.dsp.exec_cmd("workgroups open"))

-- Snap a floating window to a screen region.
hl.bind("SUPER + ALT + LEFT", function() floating_actions.snap_active_window(0, 0.5, 0, 1) end)
hl.bind("SUPER + ALT + RIGHT", function() floating_actions.snap_active_window(0.5, 1, 0, 1) end)
hl.bind("SUPER + ALT + UP", function() floating_actions.snap_active_window(0, 1, 0, 0.5) end)
hl.bind("SUPER + ALT + DOWN", function() floating_actions.snap_active_window(0, 1, 0.5, 1) end)
hl.bind("mouse:272", floating_actions.release_drag, {
  release = true,
  ignore_mods = true,
  non_consuming = true,
})

-- Screenshots
hl.bind("print", hl.dsp.exec_cmd("screencapture shot all"))
hl.bind("SUPER + print", hl.dsp.exec_cmd("screencapture shot monitor"))
hl.bind("SUPER + S", hl.dsp.exec_cmd("screencapture shot area"))
hl.bind("SUPER + D", hl.dsp.exec_cmd("screencapture record area"))
hl.bind("SUPER + ALT + E", hl.dsp.exec_cmd("screencapture extract area eng"))
hl.bind("SUPER + ALT + T", hl.dsp.exec_cmd("screencapture extract area pl"))
hl.bind("SUPER + SHIFT + C", hl.dsp.exec_cmd("hyprpicker -a -q -r"))

-- Media keys (bindel = locked + repeating, bindl = locked)
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), { locked = true, repeating = true })
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true })
hl.bind("F9", hl.dsp.exec_cmd("wpctl set-mute -p $(hyprctl activewindow -j | jq '.pid') toggle"), { locked = true })
hl.bind("F12", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { locked = true })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { locked = true })

-- Mouse drag/resize
hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind("SUPER + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- ========== WINDOW RULES ==========

hl.window_rule({
  name = "windowrule-1",
  match = { class = ".*" },
  suppress_event = "maximize",
})

hl.window_rule({
  name = "windowrule-2",
  match = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false },
  no_focus = true,
})

-- Smart gaps/borders part 2 (part 1 is WORKSPACE RULES below)
hl.window_rule({
  name = "windowrule-3",
  match = { float = false, workspace = "w[tv1]" },
  border_size = 0,
  rounding = 0,
})

hl.window_rule({
  name = "windowrule-4",
  match = { float = false, workspace = "f[1]" },
  border_size = 0,
  rounding = 0,
})

hl.window_rule({
  name = "windowrule-emulator",
  match = { class = "^(Emulator)$" },
  float = true,
})

hl.window_rule({
  name = "windowrule-waydroid",
  match = { class = "(?i).*waydroid.*" },
  float = true,
})

hl.window_rule({
  name = "windowrule-floating-terminal",
  match = { class = "^(wezterm-float)$" },
  float = true,
})

-- ========== WORKSPACE RULES ==========
-- Smart gaps/borders part 1 (deduped: monitors.nix + window-rules.nix emitted these twice).

hl.workspace_rule({ workspace = "w[tv1]", gaps_in = 0, gaps_out = 0 })
hl.workspace_rule({ workspace = "f[1]", gaps_in = 0, gaps_out = 0 })

-- ========== XWAYLAND ==========

hl.config({ xwayland = { force_zero_scaling = true } })

-- ========== PLUGINS ==========

-- hl.config({
--   plugin = {
--     gloview = {
--       layout = "rows",
--       gap = 40,
--       padding = 80,
--       padding_top = 30,
--       padding_bottom = 80,
--       duration = 0,
--       blur = 0.7,
--       switch_animation = 0,
--       anchor = "top",
--       focus_follows_mouse = 0,
--       scroll_switches_workspace = 1,
--       passthrough_keys = 0,
--       exit_on_click = 1,
--       exit_on_switch = 0,
--       key_close = "escape",
--       key_next_workspace = "e",
--       key_prev_workspace = "q",
--       key_activate = "tab, enter",
--       key_close_window = "c",
--       key_left = "a, left",
--       key_right = "d, right",
--       key_up = "w, up",
--       key_down = "s, down",
--       key_desktop = "z",
--       key_all_workspaces = "x",
--       key_workspace = "1,2,3,4,5,6,7,8,9,0",
--       show_all_workspaces = 0,
--       show_empty = 1,
--       dynamic_workspaces = 1,
--       autodelete_empty = 1,
--       show_workspace_labels = 1,
--       show_window_labels = 1,
--       show_special = 0,
--       strip_all_card = 0,
--       drag_to_swap = 1,
--       switch_on_drop = 0,
--       switch_on_new_workspace = 1,
--       hide_top_layers = 0,
--       hide_overlay_layers = 0,
--       above_namespaces = "",
--       debug_logs = 0,
--       select_border_size = 4,
--       select_border = primary,
--       backdrop_color = 0x73070a10,
--       strip_band_color = 0x24000000,
--       strip_card_color = 0x3a0e131c,
--       strip_active_color = primary,
--       strip_active_border = primary,
--       strip_hover_border = secondary,
--       strip_active_border_size = 1,
--       strip_hover_border_size = 1,
--       strip_plus_color = 0xd0eef4ff,
--       preview_bg = 0xff14181f,
--       shadow_color = 0x70000000,
--       hover_border = secondary,
--       hover_border_size = 2,
--     },
--   },
-- })

hl.bind("SUPER + TAB", function()
  hl.plugin.scrolloverview.overview("toggle all")
end)
