local M = {
  options = {
    follow_mouse = 2,
    edge_snap_distance = 16,
    corner_snap_distance = 120,
    snap_poll_interval_ms = 20,
  },
}

function M.configure(options)
  options = options or {}
  local hl = _G.hl
  local titlebar = options.titlebar
  local titlebar_height = options.titlebar_height or 24
  local follow_mouse = options.follow_mouse or M.options.follow_mouse
  local edge_snap_distance = options.edge_snap_distance or M.options.edge_snap_distance
  local corner_snap_distance = options.corner_snap_distance or M.options.corner_snap_distance
  local snap_poll_interval_ms = options.snap_poll_interval_ms or M.options.snap_poll_interval_ms
  -- Layout switchers
  local floating_tag = "nixflake-mode-floated"
  local floating_opt_out_tag = "nixflake-mode-float-opt-out"
  local workspace_modes = {}
  local floating_layouts = {}
  local valid_modes = {
    floating = true,
    master = true,
    dwindle = true,
    scrolling = true,
    scrolling_v = true,
  }
  local valid_tiled_layouts = {
    master = true,
    dwindle = true,
    scrolling = true,
    scrolling_v = true,
  }
  local pending_float_spots = {}
  local place_floating
  local reconcile_window
  local reconcile_workspace

  local function shell_quote(value)
    return "'" .. tostring(value):gsub("'", "'\\''") .. "'"
  end

  local function report_mode_error(message)
    print("[hyprland floating mode] " .. message)
  end

  local function mode_state_paths()
    local state_home = os.getenv("XDG_STATE_HOME")
    if not state_home or state_home == "" then
      local home = os.getenv("HOME")
      if not home or home == "" then
        return nil, nil
      end
      state_home = home .. "/.local/state"
    end
    local directory = state_home .. "/nixflake"
    return directory, directory .. "/hyprland-workspaces"
  end

  local function save_workspace_modes()
    local directory, path = mode_state_paths()
    if not path then
      report_mode_error("HOME and XDG_STATE_HOME are unset; workspace modes cannot be saved")
      return false
    end

    local ok, _, code = os.execute("mkdir -p " .. shell_quote(directory))
    if not (ok == true or ok == 0) then
      report_mode_error("could not create state directory (exit " .. tostring(code or ok) .. ")")
      return false
    end

    local temporary = path .. ".tmp"
    local file, err = io.open(temporary, "w")
    if not file then
      report_mode_error("could not write workspace state: " .. tostring(err))
      return false
    end

    local ids = {}
    for id in pairs(workspace_modes) do
      ids[#ids + 1] = id
    end
    table.sort(ids)

    for _, id in ipairs(ids) do
      local mode = workspace_modes[id]
      local layout = floating_layouts[id]
      local line = tostring(id) .. "\t" .. mode
      if mode == "floating" and layout then
        line = line .. "\t" .. layout
      end
      local wrote, write_error = file:write(line .. "\n")
      if not wrote then
        file:close()
        os.remove(temporary)
        report_mode_error("could not write workspace state: " .. tostring(write_error))
        return false
      end
    end

    local closed, close_error = file:close()
    if not closed then
      os.remove(temporary)
      report_mode_error("could not close workspace state: " .. tostring(close_error))
      return false
    end

    local renamed, rename_error = os.rename(temporary, path)
    if not renamed then
      os.remove(temporary)
      report_mode_error("could not replace workspace state: " .. tostring(rename_error))
      return false
    end
    return true
  end

  local function load_workspace_modes()
    local _, path = mode_state_paths()
    if not path then
      report_mode_error("HOME and XDG_STATE_HOME are unset; workspace modes cannot be restored")
      return
    end

    local file, err = io.open(path, "r")
    if not file then
      if err and not err:match("No such file") then
        report_mode_error("could not read workspace state: " .. tostring(err))
      end
      return
    end

    for line in file:lines() do
      local id_text, mode, layout = line:match("^(%d+)\t([%w_]+)\t?([%w_]*)$")
      local id = tonumber(id_text)
      if id and id > 0 and valid_modes[mode] then
        workspace_modes[id] = mode
        if mode == "floating" then
          floating_layouts[id] = valid_tiled_layouts[layout] and layout or "master"
        end
      elseif line ~= "" then
        report_mode_error("ignoring invalid saved workspace mode: " .. line)
      end
    end
    file:close()
  end

  local function workspace_id(window_or_workspace)
    local workspace = window_or_workspace and (window_or_workspace.workspace or window_or_workspace)
    local id = workspace and tonumber(workspace.id)
    return id and id > 0 and id or nil
  end

  local function apply_layout_rule(id, mode)
    local rule = { workspace = tostring(id), layout = mode }
    if mode == "scrolling_v" then
      rule.layout = "scrolling"
      rule.layout_opts = { direction = "down" }
    elseif mode == "scrolling" then
      rule.layout_opts = { direction = "right" }
    end
    hl.workspace_rule(rule)
  end

  local function has_window_tag(window, tag)
    for _, tagged in ipairs(hl.get_windows({ tag = tag })) do
      if tagged.address == window.address then
        return true
      end
    end
    return false
  end

  local function geometry_of(window)
    local at = window.at
    local size = window.size
    if type(at) ~= "table" or type(size) ~= "table" then
      return nil
    end
    return { x = at.x, y = at.y, width = size.x, height = size.y }
  end

  local last_dock_auto_hide
  local last_follow_mouse
  local function sync_follow_mouse(target_workspace)
    local workspace = target_workspace or hl.get_active_workspace()
    local id = workspace_id(workspace)
    local floating = id and workspace_modes[id] == "floating" or false
    local follow_mouse_mode = floating and follow_mouse or 1
    if last_follow_mouse ~= follow_mouse_mode then
      last_follow_mouse = follow_mouse_mode
      hl.config({ input = { follow_mouse = follow_mouse_mode } })
    end
  end

  local function sync_noctalia_dock(target_workspace)
    local workspace = target_workspace or hl.get_active_workspace()
    local id = workspace_id(workspace)
    local floating = id and workspace_modes[id] == "floating" or false
    local auto_hide = not floating
    if last_dock_auto_hide == auto_hide then
      return
    end
    last_dock_auto_hide = auto_hide

    local value = auto_hide and "true" or "false"
    local reserve_space = floating and "true" or "false"
    local command = "noctalia msg config-set dock.smart_auto_hide false"
      .. " && noctalia msg config-set dock.auto_hide " .. value
      .. " && noctalia msg config-set dock.reserve_space " .. reserve_space
      .. " || notify-send -u critical 'Hyprland' 'Could not update Noctalia dock mode'"
    hl.exec_cmd(command)
  end

  load_workspace_modes()
  sync_follow_mouse()

  local function set_workspace_mode(id, mode, saved_layout)
    if not id or id < 1 then
      return
    end

    if mode == "floating" then
      local current = workspace_modes[id]
      if current ~= "floating" then
        local workspace = hl.get_active_workspace()
        local layout = saved_layout or current or (workspace and workspace.tiled_layout) or "master"
        if not valid_tiled_layouts[layout] then layout = "master" end
        floating_layouts[id] = layout
      elseif saved_layout then
        floating_layouts[id] = saved_layout
      end
      workspace_modes[id] = "floating"
      save_workspace_modes()
      reconcile_workspace(id)
    else
      workspace_modes[id] = mode
      floating_layouts[id] = nil
      save_workspace_modes()
      apply_layout_rule(id, mode)
      reconcile_workspace(id)
    end
    sync_follow_mouse()
    sync_noctalia_dock()
  end

  local function set_layout(name)
    local workspace = hl.get_active_workspace()
    local id = workspace_id(workspace)
    if id then
      set_workspace_mode(id, name)
    end
  end

  local function is_vertical_scrolling()
    local id = workspace_id(hl.get_active_workspace())
    return id and workspace_modes[id] == "scrolling_v" or false
  end

  local function toggle_workspace_mode()
    local workspace = hl.get_active_workspace()
    local id = workspace_id(workspace)
    if not id then return end
    if workspace_modes[id] == "floating" then
      set_workspace_mode(id, floating_layouts[id] or workspace.tiled_layout or "master")
    else
      set_workspace_mode(id, "floating")
    end
  end

  -- Raise floating windows when focus moves to them (e.g. hover)
  hl.on("window.active", function(w)
    if w and w.floating then
      hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top" }))
    end
  end)

  -- ========== FLOATING WINDOW GEOMETRY ==========
  -- Static window rules only apply when a window opens, so windows toggled to
  -- float later are sized here.
  local float_margin = 20

  local function goes_right(class)
    return class:find("wezterm", 1, true)
      or class:find("luciole", 1, true)
      or class:find("xdg-desktop-portal-gtk", 1, true)
  end

  local function goes_left(class)
    return class:find("code", 1, true)
  end

  local function monitor_dimensions(monitor)
    local mode = monitor.mode or {}
    local scale = monitor.scale or 1
    local width = mode.width or monitor.width
    local height = mode.height or monitor.height
    if not width or not height or scale <= 0 then return nil end
    width, height = width / scale, height / scale
    if (monitor.transform or 0) % 2 == 1 then
      width, height = height, width
    end
    return width, height, scale
  end

  local function usable_area(monitor)
    local reserved = monitor.reserved or {}
    local width, height = monitor_dimensions(monitor)
    if not width or not height then return nil end
    local left = reserved.left or 0
    local right = reserved.right or 0
    local top = reserved.top or 0
    local bottom = reserved.bottom or 0
    return {
      x = monitor.x + left,
      y = monitor.y + top,
      width = width - left - right,
      height = height - top - bottom,
    }
  end

  -- Shift left until the spot is free so stacked floats don't hide each other.
  local function cascade(w, x, y, width, left)
    local step = math.max(1, math.floor(width * 0.2))
    local taken = {}
    for _, other in ipairs(hl.get_windows({ floating = true })) do
      local at = other.at
      if other.address ~= w.address and type(at) == "table" then
        taken[math.floor(at.x) .. "," .. math.floor(at.y)] = true
      end
    end
    while taken[math.floor(x) .. "," .. math.floor(y)] and x > left do
      x = math.max(left, x - step)
    end
    return x
  end

  place_floating = function(w, spot)
    local mon = w.monitor
    if not mon then return end

    local class = (w.class or ""):lower()
    if not spot and class:find("brave", 1, true) then return end
    local area = usable_area(mon)
    if not area or area.width <= 0 or area.height <= 0 then return end
    local left, top = area.x, area.y
    local area_w, area_h = area.width, area.height
    local bar_height = titlebar and titlebar_height or 0

    local x, y, width, height
    local fits = spot
      and spot.x >= left
      and spot.x + spot.width <= left + area_w
      and spot.y >= top
      and spot.y + spot.height <= top + area_h
    local fills = spot
      and spot.width > area_w * 0.9
      and spot.height > area_h * 0.9

    if fits and not fills then
      x = spot.x + float_margin
      y = spot.y + float_margin + bar_height
      width = math.max(240, spot.width - float_margin * 2)
      height = math.max(160, spot.height - float_margin * 2 - bar_height)
    elseif goes_right(class) then
      width = math.floor(area_w / 2) - float_margin * 2
      height = area_h - float_margin * 2 - bar_height
      x = left + math.floor(area_w / 2) + float_margin
      y = top + float_margin + bar_height
    elseif goes_left(class) then
      width = math.floor(area_w / 2) - float_margin * 2
      height = area_h - float_margin * 2 - bar_height
      x = left + float_margin
      y = top + float_margin + bar_height
    else
      width = math.floor(area_w * 0.6)
      height = math.floor(area_h * 0.6) - bar_height
      x = left + math.floor((area_w - width) / 2)
      y = top + math.floor((area_h - height - bar_height) / 2) + bar_height
    end

    width = math.min(area_w, math.max(1, math.min(width, area_w - float_margin * 2)))
    height = math.min(area_h, math.max(1, math.min(height, area_h - float_margin * 2 - bar_height)))
    x = cascade(w, x, y, width, left)
    x = math.max(left, math.min(x, left + area_w - width))
    local min_y = top + bar_height
    local max_y = math.max(min_y, top + area_h - height)
    y = math.max(min_y, math.min(y, max_y))

    hl.dispatch(hl.dsp.window.resize({ window = w, x = width, y = height, relative = false }))
    hl.dispatch(hl.dsp.window.move({ window = w, x = x, y = y, relative = false }))
  end

  local function tile_for_mode(w)
    if not has_window_tag(w, floating_tag) or (w.fullscreen or 0) ~= 0 then
      return
    end

    pending_float_spots[w.address] = nil
    hl.dispatch(hl.dsp.window.tag({ tag = "-" .. floating_tag, window = w }))
    if w.floating and not w.pinned then
      hl.dispatch(hl.dsp.window.float({ window = w, action = "off" }))
    end
  end

  reconcile_window = function(w, target_workspace)
    if not w then return end
    local id = workspace_id(target_workspace or w.workspace)
    local mode = id and workspace_modes[id]
    local owned = has_window_tag(w, floating_tag)

    if mode == "floating" then
      reconcile_workspace(id, w)
    elseif owned then
      tile_for_mode(w)
    end
  end

  reconcile_workspace = function(id, extra_window)
    local windows = hl.get_workspace_windows(tostring(id))
    local found = false
    for _, w in ipairs(windows) do
      if extra_window and w.address == extra_window.address then
        found = true
        break
      end
    end
    if extra_window and not found then
      windows[#windows + 1] = extra_window
    end

    if workspace_modes[id] == "floating" then
      local claims = {}
      for _, w in ipairs(windows) do
        if not w.floating
          and (w.fullscreen or 0) == 0
          and not w.pinned
          and not has_window_tag(w, floating_opt_out_tag)
        then
          local spot = geometry_of(w)
          hl.dispatch(hl.dsp.window.tag({ tag = "+" .. floating_tag, window = w }))
          if spot then pending_float_spots[w.address] = spot end
          claims[#claims + 1] = { window = w, spot = spot }
        end
      end

      for _, claim in ipairs(claims) do
        hl.dispatch(hl.dsp.window.float({ window = claim.window, action = "on" }))
        if pending_float_spots[claim.window.address] then
          pending_float_spots[claim.window.address] = nil
          if claim.spot then place_floating(claim.window, claim.spot) end
        end
      end
    else
      for _, w in ipairs(windows) do
        if has_window_tag(w, floating_opt_out_tag) then
          hl.dispatch(hl.dsp.window.tag({ tag = "-" .. floating_opt_out_tag, window = w }))
        end
        reconcile_window(w, { id = id })
      end
    end
  end

  local function snap_window(w, x0, x1, y0, y1, monitor)
    if not w or not w.floating or not (monitor or w.monitor) then return end
    local area = usable_area(monitor or w.monitor)
    if not area then return end
    if (w.fullscreen or 0) ~= 0 then
      local mode = w.fullscreen == 1 and "maximized" or "fullscreen"
      hl.dispatch(hl.dsp.window.fullscreen({ mode = mode, action = "unset", window = w }))
    end
    local bar_height = titlebar and titlebar_height or 0
    local width = math.floor(area.width * (x1 - x0))
    local height = math.floor(area.height * (y1 - y0)) - bar_height
    local x = area.x + math.floor(area.width * x0)
    local y = area.y + math.floor(area.height * y0) + bar_height

    hl.dispatch(hl.dsp.window.resize({
      window = w,
      x = math.max(1, math.min(area.width, width)),
      y = math.max(1, math.min(area.height - bar_height, height)),
      relative = false,
    }))
    hl.dispatch(hl.dsp.window.move({ window = w, x = x, y = y, relative = false }))
    hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = w }))
  end

  local function snap_active_window(x0, x1, y0, y1)
    snap_window(hl.get_active_window(), x0, x1, y0, y1)
  end

  local function is_snap_candidate(w)
    local id = workspace_id(w)
    return w
      and w.floating
      and (w.fullscreen or 0) == 0
      and id
      and workspace_modes[id] == "floating"
  end

  local function window_by_address(address)
    for _, w in ipairs(hl.get_windows()) do
      if w.address == address then return w end
    end
  end

  local function monitor_bounds(monitor)
    local width, height, scale = monitor_dimensions(monitor)
    if not width or not height then return nil end
    return { x = monitor.x, y = monitor.y, width = width, height = height, scale = scale }
  end

  local function edge_snap_zone(cursor, monitor)
    local bounds = monitor_bounds(monitor)
    if not bounds then return nil end
    local edge = edge_snap_distance / bounds.scale
    local corner = corner_snap_distance / bounds.scale
    local left = cursor.x <= bounds.x + edge
    local right = cursor.x >= bounds.x + bounds.width - edge
    local top = cursor.y <= bounds.y + edge
    local bottom = cursor.y >= bounds.y + bounds.height - edge
    local near_left = cursor.x <= bounds.x + corner
    local near_right = cursor.x >= bounds.x + bounds.width - corner
    local near_top = cursor.y <= bounds.y + corner
    local near_bottom = cursor.y >= bounds.y + bounds.height - corner

    if (top and near_left) or (left and near_top) then return "top-left" end
    if (top and near_right) or (right and near_top) then return "top-right" end
    if (bottom and near_left) or (left and near_bottom) then return "bottom-left" end
    if (bottom and near_right) or (right and near_bottom) then return "bottom-right" end
    if top then return "maximize" end
    if left then return "left" end
    if right then return "right" end
  end

  local function snap_dragged_window(state)
    local w = window_by_address(state.address)
    local monitor = hl.get_monitor_at(state.dropx, state.dropy) or hl.get_monitor_at_cursor()
    if not is_snap_candidate(w) or not monitor then return end

    local zone = edge_snap_zone({ x = state.dropx, y = state.dropy }, monitor)
    if zone == "maximize" then
      hl.dispatch(hl.dsp.window.fullscreen({ mode = "maximized", action = "set", window = w }))
      return
    end

    local zones = {
      left = { 0, 0.5, 0, 1 },
      right = { 0.5, 1, 0, 1 },
      ["top-left"] = { 0, 0.5, 0, 0.5 },
      ["top-right"] = { 0.5, 1, 0, 0.5 },
      ["bottom-left"] = { 0, 0.5, 0.5, 1 },
      ["bottom-right"] = { 0.5, 1, 0.5, 1 },
    }
    local bounds = zones[zone]
    if bounds then
      snap_window(w, bounds[1], bounds[2], bounds[3], bounds[4], monitor)
    end
  end

  local previous_drag_sample
  local active_drag
  local function release_drag(update_cursor)
    if not active_drag then return end
    local cursor = hl.get_cursor_pos()
    if update_cursor ~= false and cursor then
      active_drag.dropx, active_drag.dropy = cursor.x, cursor.y
    end
    local state = active_drag
    active_drag = nil
    snap_dragged_window(state)
  end

  -- Detect titlebar and modifier-assisted drags; Hyprland exposes no drag event.
  hl.timer(function()
    local w = hl.get_active_window()
    local cursor = hl.get_cursor_pos()
    if not w or not cursor then
      if active_drag then release_drag(false) end
      previous_drag_sample = nil
      return
    end

    local sample = {
      address = w.address,
      x = w.at.x,
      y = w.at.y,
      width = w.size.x,
      height = w.size.y,
      cursor_x = cursor.x,
      cursor_y = cursor.y,
    }
    local previous = previous_drag_sample
    previous_drag_sample = sample

    if active_drag then
      if sample.address ~= active_drag.address then
        release_drag(false)
        return
      end
      if previous then
        local moved = sample.x ~= previous.x or sample.y ~= previous.y
        local cursor_moved = sample.cursor_x ~= previous.cursor_x or sample.cursor_y ~= previous.cursor_y
        if cursor_moved and not moved then
          release_drag(false)
          return
        end
        if moved and cursor_moved then
          active_drag.dropx, active_drag.dropy = sample.cursor_x, sample.cursor_y
        end
      end
      return
    end

    if not previous or previous.address ~= sample.address or not is_snap_candidate(w) then return end
    local moved = sample.x ~= previous.x or sample.y ~= previous.y
    local same_size = sample.width == previous.width and sample.height == previous.height
    local cursor_moved = sample.cursor_x ~= previous.cursor_x or sample.cursor_y ~= previous.cursor_y
    local follows_cursor = math.abs((sample.x - previous.x) - (sample.cursor_x - previous.cursor_x)) <= 2
      and math.abs((sample.y - previous.y) - (sample.cursor_y - previous.cursor_y)) <= 2
    if moved and same_size and cursor_moved and follows_cursor then
      active_drag = {
        address = sample.address,
        dropx = sample.cursor_x,
        dropy = sample.cursor_y,
      }
    end
  end, { type = "repeat", timeout = snap_poll_interval_ms })

  hl.on("window.update_state", function(w, changes)
    if not w then return end
    if changes.float == true then
      if has_window_tag(w, floating_opt_out_tag) then
        hl.dispatch(hl.dsp.window.tag({ tag = "-" .. floating_opt_out_tag, window = w }))
      end
      local spot = pending_float_spots[w.address]
      pending_float_spots[w.address] = nil
      if spot then
        place_floating(w, spot)
      elseif not has_window_tag(w, floating_tag) then
        place_floating(w)
      end
    elseif changes.float == false and has_window_tag(w, floating_tag) then
      local id = workspace_id(w)
      hl.dispatch(hl.dsp.window.tag({ tag = "-" .. floating_tag, window = w }))
      if id and workspace_modes[id] == "floating" then
        hl.dispatch(hl.dsp.window.tag({ tag = "+" .. floating_opt_out_tag, window = w }))
      end
    end
  end)

  hl.on("window.open", function(w)
    if not w then return end
    local ws = w.workspace or hl.get_active_workspace()
    if ws and workspace_modes[workspace_id(ws)] == "floating" then
      reconcile_window(w, ws)
      if w.floating and not has_window_tag(w, floating_tag) and goes_right((w.class or ""):lower()) then
        place_floating(w)
      end
    elseif w.floating and goes_right((w.class or ""):lower()) then
      place_floating(w)
    end
  end)

  hl.on("window.move_to_workspace", function(w, workspace)
    hl.timer(function()
      reconcile_window(w, workspace)
      sync_noctalia_dock()
    end, { type = "oneshot", timeout = 1 })
  end)

  hl.on("window.fullscreen", function(w)
    hl.timer(function() reconcile_window(w) end, { type = "oneshot", timeout = 1 })
  end)

  hl.on("workspace.active", function(workspace)
    local id = workspace_id(workspace)
    if id and workspace_modes[id] == "floating" then
      reconcile_workspace(id)
    end
    sync_follow_mouse(workspace)
    sync_noctalia_dock(workspace)
  end)

  hl.on("monitor.focused", function()
    sync_follow_mouse()
    sync_noctalia_dock()
  end)

  for id, mode in pairs(workspace_modes) do
    if mode == "floating" then
      reconcile_workspace(id)
    else
      apply_layout_rule(id, mode)
    end
  end

  return {
    set_layout = set_layout,
    is_vertical_scrolling = is_vertical_scrolling,
    toggle_workspace_mode = toggle_workspace_mode,
    snap_active_window = snap_active_window,
    release_drag = release_drag,
  }
end

return M
