-- The elevators: aim with zex_target and choose the floor. Without it: the card of zex_interact, E and the arrows. Without
-- both: /floor, once it is on in config.commands.lua. The elevator itself moves in ZexM, the same for everyone.
--
-- The functions of ZexM, all in this place.
local Engine = {
  ready = type(ZexM) == 'table' and ZexM.GetElevator ~= nil and ZexM.GetElevatorInside ~= nil and ZexM.RequestElevator ~= nil and ZexM.TakeElevators ~= nil,
  near = function(at, radius) return ZexM.GetElevator(at, radius) end,
  inside = function() return ZexM.GetElevatorInside(PlayerPedId()) end,
  go = function(e, floor) ZexM.RequestElevator(e.id, floor) end,
  take = function(on) ZexM.TakeElevators(on) end,   -- the game no longer offers them. Given back by itself when this stops
}
local REACH = 3.5            -- metres: from the player to the cabin at this floor, not to its button. ZexM refuses beyond 4
local E, UP, DOWN = 38, 172, 173
local rules                  -- nil: the module is off

local function rulesOf(e)
  local best, far
  for _, r in ipairs(e.coords and rules or {}) do
    local d = #(vector2(r.x, r.y) - vector2(e.coords.x, e.coords.y))
    if d <= r.near and (not far or d < far) then best, far = r, d end
  end
  return best and best.floors or {}
end
-- Its name, is it closed, and did the owner write the name.
local function floorOf(floors, n)
  for _, f in ipairs(floors) do if f.n == n then return f.name or ZEX.Text('elevator_floor', n), f.closed, f.name ~= nil end end
  return ZEX.Text('elevator_floor', n)
end
-- The floor where the player stands, or nil.
local function standsAt(e)
  local z, best, far = GetEntityCoords(PlayerPedId()).z - 1.0, nil, 1.5   -- from their feet
  for n, h in pairs(e.heights or {}) do
    if math.abs(z - h) < far then best, far = n, math.abs(z - h) end
  end
  return best
end
local function waits(e, floor) return not e.moving and e.floor == floor and (e.doors or 0) > 0.5 end   -- there, and open

-- With zex_target ------------------------------------------------------------------------------------

local function choices(t)
  if t.aimed == 'player' or t.aimed == 'ped' then return end   -- someone in front: their choices, not the floors
  local e = Engine.inside()
  if e then
    local floors, list, now = rulesOf(e), {}, e.moving and e.target or e.floor
    for n = e.floors, 1, -1 do
      local name, closed, named = floorOf(floors, n)
      local current = n == now
      local off = not current and (closed or e.broken or e.locked and e.locked[n]) and true or false
      list[#list + 1] = { id = n, text = name, badge = named and n or nil, icon = 'lift', current = current, disabled = off,
        note = current and ZEX.Text('elevator_here') or off and ZEX.Text(e.broken and 'elevator_broken' or 'elevator_closed') or nil,
        start = now ~= nil and n == (now < e.floors and now + 1 or now - 1),   -- the list opens next to where they are
        action = function() Engine.go(e, n) end }
    end
    return list
  end
  e = t.look and Engine.near(t.coords, REACH)
  local seen = e and Engine.near(t.look, REACH)
  local floor = seen and seen.id == e.id and standsAt(e)
  if not floor or waits(e, floor) then return end
  local at = e.buttons and e.buttons[floor]
  if at and #(at - t.look) < 1.0 then return end   -- on its button: the same line is there already, below. The doors call it too
  if e.broken then return { { text = ZEX.Text('elevator_broken'), disabled = true } } end
  return { { text = ZEX.Text('elevator_call'), icon = 'lift', action = function() Engine.go(e, floor) end } }
end

-- The button outside, once ZexM has seen it from close: a place of its own, with its dot.
local AHEAD = 8.0            -- metres: the dot is there before the player is
local button                 -- { target, id, floor, at }
local function place(e, floor)
  local at = e and floor and e.buttons and e.buttons[floor] or nil
  if button and (not at or button.id ~= e.id or button.floor ~= floor or #(button.at - at) > 0.05) then
    ZEX.RemoveTarget(button.target)
    button = nil
  end
  if button or not at then return end
  local id = e.id
  local function now()       -- where it is at this moment
    local l = Engine.near(GetEntityCoords(PlayerPedId()), REACH)
    return l and l.id == id and not Engine.inside() and not waits(l, floor) and l or nil
  end
  button = { id = id, floor = floor, at = at, target = ZEX.AddTarget({ coords = at, radius = 0.6 }, {
    { text = ZEX.Text('elevator_call'), icon = 'lift', distance = REACH, condition = function() local l = now() return l ~= nil and not l.broken end,
      action = function() local l = now() if l then Engine.go(l, floor) end end },
    { text = ZEX.Text('elevator_broken'), distance = REACH, disabled = true, condition = function() local l = now() return l ~= nil and l.broken == true end },
  }) }
end
local function buttons()
  CreateThread(function()
    while true do
      local e = ZEX.HasTarget() and not Engine.inside() and Engine.near(GetEntityCoords(PlayerPedId()), AHEAD) or nil
      place(e, e and standsAt(e))
      Wait(1000)
    end
  end)
end

-- Without zex_target ---------------------------------------------------------------------------------

local turn = 0
local function pressed(key)
  DisableControlAction(0, key, true)
  return IsDisabledControlJustPressed(0, key)
end
local function card()
  turn = turn + 1
  local mine = turn
  CreateThread(function()
    local shown, pick, id = nil, nil, nil
    local function show(text)
      if text == shown then return end
      shown = text
      if text then ZEX.ShowPrompt(E, text) else ZEX.HidePrompt() end
    end
    while mine == turn and rules and not ZEX.HasTarget() do
      local me = PlayerPedId()
      local free = not ZEX.IsDead() and not IsNuiFocused() and not IsPauseMenuActive() and not IsPedInAnyVehicle(me, false)
      local e = free and (Engine.inside() or Engine.near(GetEntityCoords(me), REACH)) or nil
      local inside = e and Engine.inside() ~= nil
      local floor = e and not inside and standsAt(e) or nil
      local floors = e and rulesOf(e)
      if inside and (id ~= e.id or not pick or pick > e.floors) then id, pick = e.id, math.max(1, e.floor or 1) end
      if not inside then id = nil end
      local function text()
        if not e or e.broken then return nil end
        if inside then return ZEX.Text('elevator_go', (floorOf(floors, pick))) end
        return floor and not waits(e, floor) and ZEX.Text('elevator_call') or nil
      end
      show(text())
      local stop = GetGameTimer() + 500
      while shown and mine == turn and GetGameTimer() < stop do
        local by = inside and (pressed(UP) and 1 or pressed(DOWN) and -1) or 0
        if by ~= 0 then
          for _ = 1, e.floors do   -- the closed ones are skipped
            pick = (pick + by - 1) % e.floors + 1
            if not select(2, floorOf(floors, pick)) or pick == e.floor then break end
          end
          show(text())
        end
        if pressed(E) then
          if not inside or pick ~= e.floor then Engine.go(e, inside and pick or floor) end
          break
        end
        Wait(0)
      end
      Wait(shown and 0 or 500)
    end
    if mine == turn then show(nil) end
  end)
end
AddEventHandler('zex:onTarget', function(yes) if rules and not yes then card() end end)

-- /floor 3 goes there, /floor alone calls it.
RegisterNetEvent('zex:elevatorGo', function(n)
  if not rules then return end
  local e = Engine.inside()
  if e and n and e.floors >= n and n >= 1 then return Engine.go(e, n) end
  e = not e and Engine.near(GetEntityCoords(PlayerPedId()), REACH) or nil
  local floor = e and standsAt(e)
  if floor and not n then return Engine.go(e, floor) end
  ZEX.Notify(ZEX.Text('elevator_none'), 'error')
end)
RegisterNetEvent('zex:elevatorLine', function()
  local e = rules and (Engine.inside() or Engine.near(GetEntityCoords(PlayerPedId()), REACH))
  if not e or not e.coords then return ZEX.Notify(ZEX.Text('elevator_none'), 'error') end
  TriggerServerEvent('zex:elevatorLine', e.coords.x, e.coords.y, e.coords.z, e.floors)
end)

RegisterNetEvent('zex:elevators', function(l) if rules then rules = l end end)
RegisterNetEvent('zex:settings', function(s)
  if not s.elevators then return end
  if not Engine.ready then
    if #s.elevators == 0 then return end   -- no line in Config.Elevators: nothing was asked, nothing to say
    return print('^3zexframework: this version of ZexM has no elevators for scripts, they stay as in the game. Update ZexM, or write elevators = false in Config.Modules.^7')
  end
  local first = rules == nil
  rules = s.elevators
  if not first then return end
  Engine.take(true)
  ZEX.AddTarget({ type = 'here' }, choices)
  buttons()
  card()
end)
