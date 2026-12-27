-- The point on the map belongs to the vehicle (client.lua): put by anyone aboard, seen by everyone aboard, and kept when they all get
-- out. Whoever gets in next has it, even alone. It ends when the vehicle reaches it, when someone aboard takes it off, or with the vehicle.
if not ZEX.Module('waypoint') then return end
local TOGETHER = 2000   -- milliseconds: two people who get in with a point each: within that time, the driver's comes first
local LATE = 15000      -- milliseconds: how long a seat may take to reach the server on a bad line
local SAME = 5.0        -- metres, as in client.lua
local points = {}   -- key of the vehicle → { x, y, by, brought }: who put it, and when, if a passenger got in with it
local sat = {}      -- player → { id, own, put }: they just sat down and their seat has not reached the server. put: a point they put meanwhile

-- The network id of a vehicle may serve again, its key never does.
local function keyOf(id)
  local v = ZexM.GetNetworkVehicle and ZexM.GetNetworkVehicle(id)
  return v and v.key or nil
end
-- Is src aboard, and the others aboard.
local function aboard(id, src)
  local others, here = {}, false
  for _, who in pairs(ZexM.GetVehicleOccupants and ZexM.GetVehicleOccupants(id) or {}) do
    if not ZEX.IsDead(who) then   -- the dead keep their seat, and share nothing
      if who == src then here = true else others[#others + 1] = who end
    end
  end
  return here, others
end
local function number(v)
  v = tonumber(v)
  return v and v == v and math.abs(v) < 20000 and v or nil
end
local function read(x, y)
  x, y = number(x), number(y)
  return x and y and { x = x, y = y } or nil
end
local function same(a, b) return a and b and math.abs(a.x - b.x) < SAME and math.abs(a.y - b.y) < SAME end
local function share(key, id, p, src, others)
  points[key] = p
  if p then p.by = src end
  for _, who in ipairs(others) do TriggerClientEvent('zex:waypoint', who, id, p and p.x, p and p.y) end
end

-- x, y: the new point. Without them, the point taken off is gone_x, gone_y: another one, put meanwhile, stays.
RegisterNetEvent('zex:waypoint:set', function(id, x, y, gone_x, gone_y)
  local src = source
  id = math.tointeger(tonumber(id))
  local key = id and keyOf(id)
  if not key then return end
  local here, others = aboard(id, src)
  local p, gone, turn = read(x, y), read(gone_x, gone_y), sat[src]
  if turn and turn.id == id then
    if p and here then sat[src] = nil else turn.own, turn.put = nil, p end   -- their seat is late: kept until it comes
  end
  if not here then return end
  if p then
    share(key, id, p, src, others)
  elseif points[key] and (not gone or same(points[key], gone)) then
    share(key, id, nil, src, others)
  end
end, { debit = 5 })

RegisterNetEvent('zex:waypoint:aboard', function(id, x, y, wheel)
  local src = source
  id = math.tointeger(tonumber(id))
  if not id then return end
  local turn = { id = id, own = read(x, y), at = GetGameTimer() }
  sat[src] = turn
  -- The seat reaches the server after the player sits down: at once, or late.
  local here, others = aboard(id, src)
  while not here do
    if GetGameTimer() - turn.at >= LATE then sat[src] = nil return end
    Wait(200)
    if sat[src] ~= turn then return end   -- they left, sat elsewhere or put a point
    here, others = aboard(id, src)
  end
  sat[src] = nil
  local key = keyOf(id)
  if not key then return end
  local p, mine = points[key], turn.put or turn.own
  if mine and p and not turn.put and not same(mine, p) then
    -- The vehicle has another point: it wins. Except for the driver who got in together with a passenger, and for the one
    -- who put it, put a new one on foot, and is back alone.
    local together = wheel == true and p.brought and turn.at - p.brought < TOGETHER
    if not together and not (p.by == src and #others == 0) then mine = nil end
  end
  if mine and not same(mine, p) then
    share(key, id, mine, src, others)
    if not wheel and not turn.put then mine.brought = turn.at end
    p = mine
  end
  if p then TriggerClientEvent('zex:waypoint', src, id, p.x, p.y) end
end, { debit = 5 })

RegisterNetEvent('zex:waypoint:left', function(id)
  local turn = sat[source]
  if turn and turn.id == tonumber(id) then sat[source] = nil end
end, { debit = 5 })

AddEventHandler('playerDropped', function()
  local src = tonumber(source)
  sat[src] = nil
  for _, p in pairs(points) do if p.by == src then p.by = nil end end   -- their number may serve again
end)

CreateThread(function()
  while true do
    Wait(1000)
    for key in pairs(points) do
      if (ZexM.GetVehicleFromKey(key) or 0) == 0 then points[key] = nil end   -- the vehicle is gone
    end
  end
end)
