-- The top speed and the engine of the vehicles: Config.Vehicles. Everything SixM can do for this is only called here, and
-- an older SixM simply does not do it.
--
-- SixM keeps these settings with the vehicle of the world: out of a garage, it is new. So every vehicle is looked at
-- every two seconds, and only the ones that differ are set. A setting of 1.0 is never set: another script can do it.
--   ZEX.ModelKey('sultan')                          the code of a model, as in SixM.GetNetworkVehicle(id).model
--   ZEX.SetEngineBlocked(network id, reason, on)    it cannot start while one reason is left: 'fuel', 'alarm'…
--   ZEX.RepairVehicle(network id)                   the body and the engine
local C = Config.Vehicles
local EVERY, BROKEN = 2000, 0.1   -- milliseconds; the part of its health under which an engine stops

-- MurmurHash3, 64 bits: how the game names its models.
local function turn(x, n) return x << n | x >> 64 - n end
function ZEX.ModelKey(name)
  name = tostring(name):lower()
  local A, B, n = 0x87C37B91114253D5, 0x4CF5AD432745937F, #name
  local h, g = 0, 0
  local function first(k) return turn(k * A, 31) * B end
  local function second(k) return turn(k * B, 33) * A end
  for i = 1, n - n % 16, 16 do
    local a, b = ('<i8i8'):unpack(name, i)
    h = (turn(h ~ first(a), 27) + g) * 5 + 0x52DCE729
    g = (turn(g ~ second(b), 31) + h) * 5 + 0x38495AB5
  end
  local a, b = ('<i8i8'):unpack(name:sub(n - n % 16 + 1) .. ('\0'):rep(16))
  h, g = h ~ first(a) ~ n, g ~ second(b) ~ n
  h = h + g
  g = g + h
  local function mix(k)
    k = (k ~ k >> 33) * 0xFF51AFD7ED558CCD
    k = (k ~ k >> 33) * 0xC4CEB9FE1A85EC53
    return k ~ k >> 33
  end
  return ('%016X'):format(mix(h) + mix(g))
end
ZEX.Publish('ModelKey', ZEX.ModelKey)

-- The settings of some models, over the common ones.
local special = {}
for _, g in ipairs(C.Models) do for _, name in ipairs(g.models) do special[ZEX.ModelKey(name)] = g end end
local function wanted(v, name) return special[v.model] and special[v.model][name] or C[name] end

local blocked = {}   -- network id → { key, reasons }
local function block(v, reason, on)
  local b = blocked[v.id]
  if not b and not on then return end   -- not stopped by ZEX
  if not b or b.key ~= v.key then b = { key = v.key, reasons = {} }; blocked[v.id] = b end
  b.reasons[reason] = on or nil
  local now = next(b.reasons) ~= nil
  if SixM.SetVehicleEngineBlocked and (v.engineBlocked == true) ~= now then SixM.SetVehicleEngineBlocked(v.id, now) end
  if not now then blocked[v.id] = nil end
end

ZEX.Publish('SetEngineBlocked', function(id, reason, on)
  local v = math.type(id) == 'integer' and SixM.GetNetworkVehicle and SixM.GetNetworkVehicle(id)
  if not v or type(reason) ~= 'string' or not SixM.SetVehicleEngineBlocked then return false end
  block(v, reason, on == true)
  return true
end)

ZEX.Publish('RepairVehicle', function(id)
  if math.type(id) ~= 'integer' or not SixM.RepairVehicle or not SixM.RepairVehicle(id) then return false end
  if SixM.SetVehicleEngineHealth then SixM.SetVehicleEngineHealth(id, 1.0) end
  local v = SixM.GetNetworkVehicle(id)
  if v then block(v, 'broken', false) end
  return true
end)

-- The network id of the vehicle this player is in, or nil.
function ZEX.VehicleOf(src)
  for _, v in pairs(SixM.GetNetworkVehicles and SixM.GetVehicleOccupants and SixM.GetNetworkVehicles() or {}) do
    for _, who in pairs(SixM.GetVehicleOccupants(v.id) or {}) do if who == src then return v.id end end
  end
end

local changed = {}   -- network id → key: the vehicles with another speed or another engine because of ZEX
local function set(v, f, now, value)
  if not f or value == 1 then return end
  changed[v.id] = v.key or true
  if math.abs((now or 1.0) - value) > 0.01 then f(v.id, value) end
end
-- ZEX stops: the vehicles are as they were. It sets them again if it comes back.
AddEventHandler('onResourceStop', function(resource)
  if resource ~= GetCurrentResourceName() then return end
  for id in pairs(blocked) do SixM.SetVehicleEngineBlocked(id, false) end
  for id, key in pairs(changed) do
    local v = SixM.GetNetworkVehicle(id)
    if v and (v.key or true) == key then
      if SixM.SetVehicleSpeedMultiplier and wanted(v, 'Speed') ~= 1 then SixM.SetVehicleSpeedMultiplier(id, 1.0) end
      if SixM.SetVehicleEngineFragility and wanted(v, 'EngineDamage') ~= 1 then SixM.SetVehicleEngineFragility(id, 1.0) end
    end
  end
end)
if SixM and SixM.GetNetworkVehicles and (SixM.SetVehicleSpeedMultiplier or SixM.SetVehicleEngineFragility or SixM.SetVehicleEngineBlocked) then
  CreateThread(function()
    while true do
      local here = {}
      for _, v in pairs(SixM.GetNetworkVehicles()) do
        here[v.id] = true
        set(v, SixM.SetVehicleSpeedMultiplier, v.speedMultiplier, wanted(v, 'Speed'))
        set(v, SixM.SetVehicleEngineFragility, v.engineFragility, wanted(v, 'EngineDamage'))
        local broken = v.engineHealth ~= nil and v.engineHealth <= BROKEN and wanted(v, 'EngineDamage') > 0
        if broken or blocked[v.id] then block(v, 'broken', broken) end
      end
      for _, l in ipairs({ blocked, changed }) do for id in pairs(l) do if not here[id] then l[id] = nil end end end
      Wait(EVERY)
    end
  end)
else
  if C.Speed ~= 1 or C.EngineDamage ~= 1 or #C.Models > 0 then print('^3Config.Vehicles: this version of SixM cannot change the speed nor the engine of the vehicles yet^7') end
end
