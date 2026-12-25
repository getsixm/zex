-- The point on the map belongs to the vehicle: whoever aboard puts it, everyone aboard has it, and it stays with the vehicle
-- when they get out (server.lua). Your own point is kept aside meanwhile, and comes back when you get out.
-- Nothing is drawn here: it is the point of the game, with its route.
local SAME = 5.0      -- metres: the game may move a point to the road
local SET = 1500      -- ms: the time the game takes to show a point we ask for
local NEAR = 100.0    -- metres: meanwhile, a point farther than that from ours was put by the player
local REACHED = 30.0  -- metres: the vehicle is there
local own             -- the last point this player put themselves, { x, y }
local shared          -- the point of this vehicle
local seen            -- what the map had at the last look
local asked           -- the last point we asked the map to show; nil: none
local quiet = 0       -- until then, that change on the map is ours
local blank = false   -- the map was empty at the last look: once more to be sure
local away = false    -- the vehicle was away from its point: it may now reach it

local function point()
  if not IsWaypointActive() then return nil end
  local c = GetBlipInfoIdCoord(GetFirstBlipInfoId(8))
  if not c then return nil end
  if math.abs(c.x) < 1.0 and math.abs(c.y) < 1.0 then return seen end   -- just put: the game gives its place a moment later
  return { x = c.x, y = c.y }
end
local function same(a, b, near)
  if not a or not b then return a == b end
  near = near or SAME
  return math.abs(a.x - b.x) < near and math.abs(a.y - b.y) < near
end
local function vehicle()
  if ZEX.IsDead() then return 0 end   -- dead in their seat: nothing is shared with them any more
  local v = GetVehiclePedIsIn(PlayerPedId(), false)
  return v ~= 0 and SixM.GetVehicleNetworkId and SixM.GetVehicleNetworkId(v) or 0
end
local function show(p)
  asked, quiet = p, GetGameTimer() + SET
  if p then SetNewWaypoint(p.x, p.y) else SetWaypointOff() end
end
-- The point of the vehicle is over: off the map, unless the player has put another there.
local function over()
  local p = shared
  shared = nil
  if not p then return end
  if same(own, p) then own = nil end
  if same(point(), p) or (GetGameTimer() < quiet and same(asked, p)) then show(nil) end
end

RegisterNetEvent('zex:waypoint', function(id, x, y)
  if id ~= vehicle() then return end
  x, y = tonumber(x), tonumber(y)
  if not x or not y then return over() end
  shared, away = { x = x, y = y }, false
  local now, ours = point(), not asked and GetGameTimer() < quiet
  -- They took it off while the answer was on its way: not put back, the next look tells the others.
  if not now and not ours and seen and same(seen, shared) then return end
  if not same(now, shared) then show(shared) end
end)

-- What the player did to the map since the last look, in this vehicle (0: on foot). sure: do not wait to believe an empty map.
local function look(id, sure)
  local now = point()
  if same(now, seen) then blank = false return end
  if GetGameTimer() < quiet then
    if same(now, asked, NEAR) then seen = now return end
    if not now then return end   -- between two points
  end
  if not now and not sure and not blank then blank = true return end
  local before = seen
  blank, seen = false, now
  if id == 0 then own = now return end
  if now then
    own = now
    if same(now, shared) then return end
    shared, away = now, false
    TriggerServerEvent('zex:waypoint:set', id, now.x, now.y)
  else
    local gone = shared or before
    if same(own, gone) then own = nil end
    shared = nil
    TriggerServerEvent('zex:waypoint:set', id, false, false, gone.x, gone.y)
  end
end

local function arrived(id)
  if not shared then return end
  local c = GetEntityCoords(PlayerPedId())
  if (c.x - shared.x) ^ 2 + (c.y - shared.y) ^ 2 > REACHED * REACHED then away = true return end
  if not away then return end
  local p = shared
  over()
  TriggerServerEvent('zex:waypoint:set', id, false, false, p.x, p.y)
end

local running = false
AddEventHandler('zex:settings', function(s)
  if running or not s.waypoint then return end   -- Config.Modules.waypoint is off: nothing runs
  running = true
  CreateThread(function()
    local last = 0
    seen = point()
    own = seen
    while true do
      Wait(500)
      local id = vehicle()
      look(last, id ~= last)
      if id ~= last then
        if last ~= 0 then TriggerServerEvent('zex:waypoint:left', last) end
        last, shared, away = id, nil, false
        if id ~= 0 then
          -- The point of the vehicle if it has one, else mine becomes its point.
          local me = PlayerPedId()
          local wheel = GetPedInVehicleSeat(GetVehiclePedIsIn(me, false), -1) == me
          TriggerServerEvent('zex:waypoint:aboard', id, own and own.x or false, own and own.y or false, wheel)
        elseif not same(point(), own) then
          show(own)
        end
      elseif id ~= 0 then
        arrived(id)
      end
    end
  end)
end)
