-- Instances: several worlds on the same server. Two players in different ones neither see nor hear nor hurt each
-- other, even in the same place. Instance 0 is the common world: everyone arrives there.
--
--   ZEX.CreateInstance(options)       its number. options, optional: { keep = true }, it stays when it is empty
--   ZEX.EnterInstance(number, id)     true. id: a player, or a list. Those who have left are skipped
--   ZEX.LeaveInstance(id)             true: back to the common world. A player, or a list
--   ZEX.GetInstance(id)               the number, 0 in the common world, nil if the player has left
--   ZEX.GetInstancePlayers(number)    { id, … }
--   ZEX.SameInstance(id, other)       true or false. Before a distance between two players
--   ZEX.SameInstanceAsVehicle(id, network id)   the same, for a vehicle
--   ZEX.DeleteInstance(number)        true: everyone goes back to the common world
-- A refusal is false and why: 'instance' (it does not exist, or not any more), 'left', 'unavailable' (this ZexM has none).
--   zex:instanceChanged (id, number, old)   zex:instanceRemoved (number)
--
-- An instance that was used and is empty is given back, unless keep. It also is when the resource that created it stops.
-- Its number does not come back soon: nobody ends up in the place of others. Only the world changes, never the position.
-- With a driver go their vehicle and everyone in it. A passenger goes alone, on foot.
-- The numbers below FIRST are never given: they are for the staff (/instance 12 5) and for scripts without ZEX.
local FIRST, LAST = 10000, 60000
local made, last = {}, FIRST - 1   -- number → { owner, keep, used }

-- Read in ZexM each time: a script can change it without ZEX.
local function read(src)
  return GetPlayerRoutingBucket and math.tointeger(tonumber(GetPlayerRoutingBucket(src))) or 0
end

local function remove(n)
  if not made[n] then return end
  made[n] = nil
  TriggerEvent('zex:instanceRemoved', n)
end

-- Gives back the empty ones. except: a player who is leaving.
local function clean(except)
  local full, empty = {}, {}
  for _, id in ipairs(GetPlayers()) do
    id = tonumber(id)
    if id ~= except then full[read(id)] = true end
  end
  for n, i in pairs(made) do if i.used and not i.keep and not full[n] then empty[#empty + 1] = n end end
  for _, n in ipairs(empty) do remove(n) end
end

-- One player. ZexM is read again after: an older one knows these functions, and does nothing.
local function move(src, n)
  local old = read(src)
  if old == n then return true end
  if not SetPlayerRoutingBucket then return false, 'unavailable' end
  local before = {}
  for _, id in ipairs(GetPlayers()) do id = tonumber(id) before[id] = read(id) end
  SetPlayerRoutingBucket(src, n)
  if read(src) ~= n then return false, 'unavailable' end
  for id, was in pairs(before) do   -- those of the vehicle too
    if DoesPlayerExist(id) and read(id) ~= was then TriggerEvent('zex:instanceChanged', id, read(id), was) end
  end
  return true
end

-- A player or a list. true if one of them at least is there now.
local function moveAll(who, n)
  local done, why = false, 'left'
  for _, id in ipairs(type(who) == 'table' and who or { who }) do
    id = math.tointeger(tonumber(id))
    if id and DoesPlayerExist(id) then
      if made[n] then made[n].used = true end
      local ok, no = move(id, n)
      if ok then done = true else why = no end
    end
  end
  if next(made) then clean() end
  if done then return true end
  return false, why
end

-- For the commands: also the numbers chosen by the staff.
function ZEX.ToInstance(who, n)
  if n < 0 or n >= FIRST and not made[n] then return false, 'instance' end
  return moveAll(who, n)
end
-- One of the numbers ZEX gives, whether it is still there or not.
function ZEX.IsOurInstance(n) return n >= FIRST and n <= LAST end
-- Given by ZEX, and still there?
function ZEX.IsInstance(n) return made[n] ~= nil end

ZEX.Publish('CreateInstance', function(options)
  for _ = FIRST, LAST do
    last = last < LAST and last + 1 or FIRST
    if not made[last] then
      made[last] = { owner = GetInvokingResource() or GetCurrentResourceName(), keep = type(options) == 'table' and options.keep == true }
      return last
    end
  end
  return false, 'maximum'
end)
ZEX.Publish('EnterInstance', function(n, who)
  if not made[n or 0] then return false, 'instance' end
  return moveAll(who, n)
end)
ZEX.Publish('LeaveInstance', function(who) return moveAll(who, 0) end)

ZEX.Publish('GetInstance', function(id)
  id = math.tointeger(tonumber(id))
  if not id or not DoesPlayerExist(id) then return nil end
  return read(id)
end)
ZEX.Publish('GetInstancePlayers', function(n)
  local l = {}
  for _, id in ipairs(GetPlayers()) do
    id = tonumber(id)
    if read(id) == n then l[#l + 1] = id end
  end
  return l
end)
ZEX.Publish('SameInstance', function(id, other)
  local a = ZEX.GetInstance(id)
  return a ~= nil and a == ZEX.GetInstance(other)
end)

-- ZexM says 0 for a vehicle that is gone: it is looked for first.
ZEX.Publish('SameInstanceAsVehicle', function(id, vehicle)
  if math.type(vehicle) ~= 'integer' or not ZexM.GetNetworkVehicle or not ZexM.GetNetworkVehicle(vehicle) then return false end
  local a = ZEX.GetInstance(id)
  return a ~= nil and a == (GetEntityRoutingBucket and math.tointeger(tonumber(GetEntityRoutingBucket(vehicle))) or 0)
end)

local function delete(n)
  for _, id in ipairs(ZEX.GetInstancePlayers(n)) do move(id, 0) end
  remove(n)
end
ZEX.Publish('DeleteInstance', function(n)
  if not made[n or 0] then return false, 'instance' end
  delete(n)
  return true
end)

AddEventHandler('playerDropped', function() if next(made) then clean(tonumber(source)) end end)
-- Another character of the account: it is somewhere else, in the common world.
AddEventHandler('zex:characterLeaving', function(src) moveAll(src, 0) end)
AddEventHandler('onResourceStop', function(resource)
  local l = {}
  for n, i in pairs(made) do if i.owner == resource or resource == GetCurrentResourceName() then l[#l + 1] = n end end
  for _, n in ipairs(l) do delete(n) end
end)
