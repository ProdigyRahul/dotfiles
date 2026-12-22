-- Keep only your personal keybinding overrides here. Add new bindings with
-- o.bind or replace defaults with o.rebind.

-- See current bindings and descriptions:
--   omarchy menu keybindings --print

-- To disable every Omarchy default binding, set this in
-- ~/.config/hypr/hyprland.lua before require("default.hypr.omarchy"), then add
-- only the bindings you want below:
--   omarchy_default_bindings = false

-- To disable only the preinstalled app/webapp bindings, set this in the same
-- place in ~/.config/hypr/hyprland.lua:
--   omarchy_preinstalled_bindings = false

-- Add a new binding. xdg-terminal-exec opens the default terminal.
-- o.bind("SUPER + SHIFT + R", "SSH", "xdg-terminal-exec -e ssh your-server")

-- Change an existing binding. o.rebind takes the same arguments as o.bind.
-- This example replaces the default file manager with Flea.
-- o.rebind("SUPER + SHIFT + F", "File manager", { launch = "flea" })

-- Disable a default binding without replacing it.
-- hl.unbind("SUPER + SHIFT + B")

-- Logitech MX Keys examples:
-- o.bind("SUPER + H", nil, "voxtype record toggle")
-- o.bind("SUPER + PERIOD", nil, { panel = "omarchy.emojis" })

-- ---------------------------------------------------------------------------
-- Workspaces by screen
--   Super + 1-5  -> main monitor (MSI MAG 255F, left), its workspaces 1-5
--   Super + 6-0  -> second monitor (MSI MP225, right), its workspaces 6-10
-- Works from either screen. Shift moves the focused window there (and follows);
-- Shift + Alt moves it silently. Monitors are matched by model, not by port, so
-- swapping cables keeps the layout. If a monitor is unplugged, the keys fall
-- back to Omarchy's default (that slot on the focused monitor).
-- Which side each monitor is on doesn't matter here. The bar shows the same split:
-- ~/.config/omarchy/plugins/rahul.workspaces/Workspaces.qml names the second one too.
-- ---------------------------------------------------------------------------
rahul_ws = {}

local SCREENS = {
  main = "MAG 255F",    -- Microstep MAG 255F E20 (200Hz)
  second = "MSI MP225", -- Microstep MSI MP225 (100Hz)
}

local function monitor_for(slot)
  local wanted = slot <= 5 and SCREENS.main or SCREENS.second
  for _, monitor in ipairs(hl.get_monitors()) do
    if not monitor.is_mirror and (monitor.description or ""):find(wanted, 1, true) then
      return monitor
    end
  end
  return nil
end

-- Omarchy's own actions, made once and reused (each call registers one).
local focus_on = {}
local function focus_action(slot, name)
  local key = slot .. "@" .. name
  focus_on[key] = focus_on[key] or o.workspaces.focus(slot, name)
  return focus_on[key]
end

local fallback_focus, fallback_move, fallback_move_silent = {}, {}, {}
local focus_fns, move_fns = {}, {}

local function move_window(slot, follow)
  local window = hl.get_active_window()
  if not window then
    return
  end

  local monitor = monitor_for(slot)
  if not monitor then
    return (follow and fallback_move[slot] or fallback_move_silent[slot])()
  end

  local id = o.workspaces.workspace_id(monitor, slot)
  local active = hl.get_active_monitor()
  local previous = active and active.active_workspace and active.active_workspace.id

  -- Make sure the target exists on its own screen first, so Hyprland doesn't
  -- create it on whichever screen has focus.
  local workspace = hl.get_workspace(id)
  local switched = false
  if not workspace or not workspace.monitor or workspace.monitor.name ~= monitor.name then
    focus_action(slot, monitor.name)()
    switched = true
  end

  hl.dispatch(hl.dsp.window.move({ workspace = tostring(id), follow = follow, window = "address:" .. window.address }))

  if not follow and switched and previous then
    hl.dispatch(hl.dsp.focus({ workspace = tostring(previous) }))
  end
end

for slot = 1, 10 do
  fallback_focus[slot] = o.workspaces.focus(slot)
  fallback_move[slot] = o.workspaces.move_window(slot)
  fallback_move_silent[slot] = o.workspaces.move_window(slot, false)

  focus_fns[slot] = function()
    local monitor = monitor_for(slot)
    if monitor then
      focus_action(slot, monitor.name)()
    else
      fallback_focus[slot]()
    end
  end
  move_fns[slot] = {
    follow = function() move_window(slot, true) end,
    silent = function() move_window(slot, false) end,
  }

  -- Let `hyprctl dispatch` and the keybindings menu run these too.
  o.bind_expressions[focus_fns[slot]] = "rahul_ws.focus(" .. slot .. ")"
  o.bind_expressions[move_fns[slot].follow] = "rahul_ws.move(" .. slot .. ", true)"
  o.bind_expressions[move_fns[slot].silent] = "rahul_ws.move(" .. slot .. ", false)"

  local key = "code:" .. tostring(slot + 9) -- the 1-0 number row
  local where = slot <= 5 and "main monitor" or "second monitor"
  o.rebind("SUPER + " .. key, "Switch to workspace " .. slot .. " (" .. where .. ")", focus_fns[slot])
  o.rebind("SUPER + SHIFT + " .. key, "Move window to workspace " .. slot .. " (" .. where .. ")", move_fns[slot].follow)
  o.rebind("SUPER + SHIFT + ALT + " .. key, "Move window silently to workspace " .. slot .. " (" .. where .. ")", move_fns[slot].silent)
end

function rahul_ws.focus(slot) return focus_fns[slot] end
function rahul_ws.move(slot, follow) return follow and move_fns[slot].follow or move_fns[slot].silent end

-- Omarchy starts every monitor on its workspace 1, and moving a workspace to
-- the other monitor keeps its number, so windows can end up on a number whose
-- key goes to the other screen. Give such a workspace a number this screen's
-- keys reach: 1 becomes 6 on the second monitor, 2 becomes 7, and so on, or the
-- first free one. With all five in use it stays put, and the bar still shows it.
local function rehome(id, base, first)
  local candidates = { base + (id - base + 4) % 10 + 1 }
  for slot = first, first + 4 do
    candidates[#candidates + 1] = base + slot
  end

  for _, target in ipairs(candidates) do
    local existing = hl.get_workspace(target)
    if not existing then
      hl.dispatch(hl.dsp.workspace.change_id({ workspace = tostring(id), id = target }))
      return
    elseif (existing.windows or 0) == 0 then
      for _, window in ipairs(hl.get_windows()) do
        if window.workspace and window.workspace.id == id then
          hl.dispatch(hl.dsp.window.move({ workspace = tostring(target), follow = false, window = "address:" .. window.address }))
        end
      end
      return
    end
  end
end

-- With one of the two unplugged every key works on the one left, so there is
-- nothing to tidy.
function rahul_ws.tidy()
  local main, second = monitor_for(1), monitor_for(6)
  if not main or not second then
    return
  end

  for first, monitor in pairs({ [1] = main, [6] = second }) do
    local base = o.workspaces.workspace_id(monitor, 1) - 1
    local strays = {}
    for _, workspace in ipairs(hl.get_workspaces()) do
      local slot = (workspace.id or 0) - base
      if not workspace.special and workspace.monitor and workspace.monitor.name == monitor.name
        and slot >= 1 and slot <= 10 and (slot < first or slot > first + 4) then
        strays[#strays + 1] = workspace.id
      end
    end
    table.sort(strays)
    for _, id in ipairs(strays) do
      rehome(id, base, first)
    end
  end
end

-- A moment later, once Omarchy has put each monitor on its own workspaces.
for _, event in ipairs({ "hyprland.start", "config.reloaded", "monitor.added", "workspace.move_to_monitor" }) do
  hl.on(event, function()
    hl.timer(rahul_ws.tidy, { type = "oneshot", timeout = 1 })
  end)
end
