#!/usr/bin/env lua
-- Bright — control gamma/temperature, persisted in monitors.toml.
-- Hyprland uses hyprsunset; other compositors use wl-gammarelay-rs.
-- Same CLI as the old brightness.py, so `bright`, the boot hook and hypridle
-- keep working; the Noctalia monitors plugin reads and writes the same file.

local HOME = os.getenv("HOME") or ""
local DIR = HOME .. "/.config"
local PATH = DIR .. "/monitors.toml"
local DEFAULT_GAMMA, DEFAULT_TEMP = "67", "5500"

local function usage(error)
  local msg = [[
Bright — Control display brightness and temperature

Usage: bright [command] [value]

Commands:
  (no command)       Apply saved gamma and temperature
  <gamma>            Set gamma and save
  gamma <value>      Set gamma and save
  temp <value>       Set temperature and save
  <gamma> <temp>     Set gamma and temperature and save
  reset              Reset to default values
  -h, --help         Print this help and exit
]]
  if error then
    io.stderr:write(msg)
    os.exit(1)
  end
  io.write(msg)
  os.exit(0)
end

local function read_lines()
  local lines = {}
  local file = io.open(PATH, "r")
  if file then
    for line in file:lines() do table.insert(lines, line) end
    file:close()
  end
  return lines
end

local function write_lines(lines)
  os.execute('mkdir -p "' .. DIR .. '"')
  local file = assert(io.open(PATH, "w"))
  file:write(table.concat(lines, "\n"), "\n")
  file:close()
end

local function load()
  local gamma, temp
  for _, line in ipairs(read_lines()) do
    local key, value = line:match("^%s*([%w_]+)%s*=%s*([^%s#]+)")
    if key == "gamma" and tonumber(value) then gamma = value end
    if key == "temp" and tonumber(value) then temp = value end
  end
  return gamma or DEFAULT_GAMMA, temp or DEFAULT_TEMP
end

local function save(gamma, temp)
  local lines, seen_gamma, seen_temp = {}, false, false
  for _, line in ipairs(read_lines()) do
    if line:match("^%s*gamma%s*=") then
      table.insert(lines, "gamma = " .. gamma)
      seen_gamma = true
    elseif line:match("^%s*temp%s*=") then
      table.insert(lines, "temp = " .. temp)
      seen_temp = true
    else
      table.insert(lines, line)
    end
  end
  local extra = {}
  if not seen_gamma then table.insert(extra, "gamma = " .. gamma) end
  if not seen_temp then table.insert(extra, "temp = " .. temp) end
  local at = 1
  for i, line in ipairs(lines) do
    if line:match("^%s*%[") then at = i break end
  end
  for i = #extra, 1, -1 do table.insert(lines, at, extra[i]) end
  write_lines(lines)
end

local function is_hyprland()
  local sig = os.getenv("HYPRLAND_INSTANCE_SIGNATURE")
  local runtime = os.getenv("XDG_RUNTIME_DIR")
  if not sig or sig == "" or not runtime or runtime == "" then return false end
  local socket = runtime .. "/hypr/" .. sig .. "/.socket.sock"
  local pipe = io.popen("test -S '" .. socket:gsub("'", "'\\''") .. "' && printf y")
  local live = pipe and pipe:read("*a") == "y"
  if pipe then pipe:close() end
  return live
end

local function apply(kind, value)
  if is_hyprland() then
    os.execute("hyprctl hyprsunset " .. kind .. " " .. value .. " >/dev/null 2>&1")
  elseif kind == "gamma" then
    local brightness = math.max(0, math.min(1, tonumber(value) / 100))
    os.execute("busctl --user set-property rs.wl-gammarelay / rs.wl.gammarelay Brightness d "
      .. string.format("%.2f", brightness) .. " >/dev/null 2>&1")
  else
    local temperature = math.max(1000, math.min(10000, math.floor(tonumber(value) + 0.5)))
    os.execute("busctl --user set-property rs.wl-gammarelay / rs.wl.gammarelay Temperature q "
      .. temperature .. " >/dev/null 2>&1")
  end
end

local function set_limits(kind, value)
  assert(tonumber(value), kind .. " must be a number: " .. tostring(value))
  value = string.format("%s", value)
  apply(kind, value)
  return value
end

local gamma, temp = load()
local args = { ... }
local count = select("#", ...)

if count == 0 then
  -- Apply what the plugin (or a previous call) saved.
  apply("gamma", gamma)
  apply("temperature", temp)
elseif count == 1 then
  local arg = args[1]
  if arg == "-h" or arg == "--help" or arg == "help" then
    usage(false)
  elseif arg == "reset" then
    gamma, temp = DEFAULT_GAMMA, DEFAULT_TEMP
    save(gamma, temp)
    set_limits("gamma", gamma)
    set_limits("temperature", temp)
  else
    gamma = set_limits("gamma", arg)
    save(gamma, temp)
  end
elseif count == 2 then
  local cmd, value = args[1], args[2]
  if cmd == "gamma" then
    gamma = set_limits("gamma", value)
  elseif cmd == "temp" then
    temp = set_limits("temperature", value)
  else
    gamma = set_limits("gamma", cmd)
    temp = set_limits("temperature", value)
  end
  save(gamma, temp)
else
  usage(true)
end
