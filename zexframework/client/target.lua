-- Aiming at something and choosing what to do: shown by the resource of Config.Resources.Target (zex_target).
--
--   local id = ZEX.AddTarget({ type = 'vehicle' }, { text = 'Wash', icon = 'car', action = function(t) … end })
--   ZEX.RemoveTarget(id)
--   ZEX.HasTarget()             false: nobody shows them. Then keep a key, like the scripts of ZEX
--   ZEX.HasTarget('entities')   the same for a player, a vehicle or an object: some ZexM can only aim at places
--   event zex:onTarget (yes)     it has just started or stopped
-- What to write: zex_target/README.md. They are kept here: the resource can restart, or start later.
local kept, last = {}, 0   -- number → { owner, what, choices, id }

local function give(k) k.id = ZEX.Provide('Target', 'AddFor', k.owner, k.what, k.choices) or nil end
local function take(k)
  if k.id and ZEX.Provider('Target') then ZEX.Provide('Target', 'Remove', k.id) end
  k.id = nil
end

ZEX.Publish('HasTarget', function(what)
  if not ZEX.Provider('Target') then return false end
  return what ~= 'entities' or ZEX.Provide('Target', 'AimsAtEntities') == true
end)
ZEX.Publish('AddTarget', function(what, choices)
  local who = GetInvokingResource() or GetCurrentResourceName()
  last = last + 1
  kept[last] = { owner = who, what = what, choices = choices }
  if ZEX.Provider('Target') then give(kept[last]) elseif ZEX.HasSettings() then ZEX.Missing('Target', who) end
  return last
end)
ZEX.Publish('RemoveTarget', function(id)
  if not kept[id] then return false end
  take(kept[id])
  kept[id] = nil
  return true
end)

local was = false
local function look()
  local now = ZEX.Provider('Target') ~= nil
  if now == was then return end
  was = now
  for _, k in pairs(kept) do if now then give(k) else k.id = nil end end
  TriggerEvent('zex:onTarget', now)
end
AddEventHandler('zex:settings', look)
AddEventHandler('onClientResourceStart', look)
AddEventHandler('onClientResourceStop', function(resource)
  for id, k in pairs(kept) do if k.owner == resource then kept[id] = nil end end   -- zex_target forgets them by itself
  SetTimeout(0, look)
end)

-- A place where something can be done: aimed at with zex_target, else the card of zex_interact and its key. The script
-- does not have to know which one the server has.
--
--   local id = ZEX.AddPoint({ coords = vector3(…), text = 'Open the shop', action = function() … end })
--   ZEX.RemovePoint(id)
-- Also: icon, distance (2 metres), key (38: E), condition (a function: true to show it), point (false: no dot, zex_target/README.md)
local points, near = {}, nil   -- number → { owner, coords, text, key, distance, condition, action, target }
local turn = 0
local OWNER = 'zexframework:point'

local function usable(p)
  if not p.condition then return true end
  local ok, yes = pcall(p.condition)
  return ok and yes ~= false and yes ~= nil
end
local function closest()
  if ZEX.IsDead() or IsNuiFocused() or IsPauseMenuActive() or IsPedInAnyVehicle(PlayerPedId(), false) then return end
  local me, best, far = GetEntityCoords(PlayerPedId()), nil, math.huge
  for id, p in pairs(points) do
    local d = #(me - p.coords)
    if d <= p.distance and d < far and usable(p) then best, far = id, d end
  end
  return best
end
local function show(id)
  if id == near then return end
  near = id
  if not ZEX.Provider('Interact') then
    if id and ZEX.HasSettings() then ZEX.Missing('Interact', points[id].owner) end
  elseif id then ZEX.Provide('Interact', 'ShowPromptFor', OWNER, points[id].key, points[id].text)
  else ZEX.Provide('Interact', 'HidePromptFor', OWNER) end
end

-- Without zex_target: twice a second, and at each image only where a key can be pressed.
local function watch()
  turn = turn + 1
  local mine = turn
  CreateThread(function()
    while mine == turn and next(points) and not was do
      show(closest())
      local stop = GetGameTimer() + 500
      while near and points[near] and mine == turn and GetGameTimer() < stop do
        local p = points[near]
        DisableControlAction(0, p.key, true)
        if IsDisabledControlJustPressed(0, p.key) and closest() == near then
          CreateThread(p.action)
          break
        end
        Wait(0)
      end
      Wait(near and 0 or 500)
    end
    if mine == turn then show(nil) end
  end)
end
local function aimed(p)
  p.target = ZEX.Provide('Target', 'AddFor', p.owner, { coords = p.coords, radius = 0.8, point = p.point },
    { text = p.text, icon = p.icon, distance = p.distance, condition = p.condition, action = p.action }) or nil
end
AddEventHandler('zex:onTarget', function(yes)
  for _, p in pairs(points) do if yes then aimed(p) else p.target = nil end end
  watch()
end)

ZEX.Publish('AddPoint', function(p)
  if type(p) ~= 'table' or not p.coords or p.text == nil or not p.action then
    error("ZEX.AddPoint: write { coords = vector3(x, y, z), text = 'Open', action = function() end }", 3)
  end
  last = last + 1
  points[last] = { owner = GetInvokingResource() or GetCurrentResourceName(), coords = vector3(p.coords.x + 0.0, p.coords.y + 0.0, p.coords.z + 0.0),
    text = tostring(p.text), icon = p.icon, key = p.key or 38, distance = tonumber(p.distance) or 2.0, condition = p.condition, action = p.action, point = p.point }
  if was then aimed(points[last]) else watch() end
  return last
end)
local function removePoint(id)
  local p = points[id]
  if not p then return false end
  if p.target and ZEX.Provider('Target') then ZEX.Provide('Target', 'Remove', p.target) end
  if near == id then show(nil) end
  points[id] = nil
  return true
end
ZEX.Publish('RemovePoint', removePoint)
AddEventHandler('onClientResourceStop', function(resource)
  for id, p in pairs(points) do if p.owner == resource then removePoint(id) end end
end)
