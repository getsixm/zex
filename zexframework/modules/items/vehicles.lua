if not ZEX.Module('items') then return end
local I, S = ZEX.Inventories, ZEX.Saving
local M = ZEX.Players.Methods

-- The key of the vehicle, for its trunk and its glovebox only: v and hexadecimal digits, as ZexM writes them. The stash
-- of a script has another name. Their last use is dated in the database, to the nearest hour.
local DATE = 'REPLACE INTO zex_vehicle_storage (owner, used_at) VALUES (?, ?)'
local function vehicleKey(owner) return owner:match('^stash:trunk:(v%x+)$') or owner:match('^stash:glovebox:(v%x+)$') end
function I.DateVehicle(inv, every)
  if inv.kind ~= 'stash' or not vehicleKey(inv.key) or (inv.seen or 0) - (inv.dated or 0) <= every then return end
  inv.dated = inv.seen
  S.Also(inv.unit, DATE, { inv.key, inv.seen })
end
table.insert(S.BeforeStop, function() for _, inv in pairs(I.all) do I.DateVehicle(inv, 0) end end)

-- The vehicles --------------------------------------------------------------------------------------
--
-- player.openVehicle(network id, 'trunk' or 'glovebox'). Each vehicle has its own two stashes, found
-- again with its key. Trunk: standing behind it, not locked, not moving. Glovebox: in the front seats.
local PARTS = { trunk = 'VehicleTrunk', glovebox = 'VehicleGlovebox' }
local TRUNK_DOOR = 5
-- The lock states that keep a player out. Not known yet (nil): open.
local LOCKED = { [2] = true, [3] = true, [5] = true, [7] = true, [10] = true, [20] = true }

local function behind(src, v)
  local p = ZEX.GetPlayerCoords(src)
  if not p then return false end
  local x, y, z, h = p.x - v.x, p.y - v.y, p.z - v.z, math.rad(v.heading)
  -- The front of a vehicle: (-sin h, cos h).
  return x * x + y * y <= 36 and math.abs(z) <= 3 and -math.sin(h) * x + math.cos(h) * y < 0
end
-- nil if this player can reach this part now, else why.
local function unreachable(src, id, part)
  local v = ZexM.GetNetworkVehicle(id)
  if not v or not v.key then return 'vehicle' end
  if not ZEX.SameInstanceAsVehicle(src, id) then return 'far' end
  if part == 'glovebox' then
    local seats = ZexM.GetVehicleOccupants(id) or {}
    return not (seats[0] == src or seats[1] == src) and 'far' or nil
  end
  if not behind(src, v) then return 'far' end
  if (v.speed or 0) > 1 then return 'moving' end
  if LOCKED[v.lock] then return 'locked' end
end

-- spawn: the name to spawn of the vehicle, from the game of the player. Only for the title.
M.openVehicle = I.Here(function(s, id, part, spawn)
  local setting = PARTS[part] and Config[PARTS[part]]
  if not setting or math.type(id) ~= 'integer' then return false, 'vehicle' end
  if setting.slots == 0 then return false, 'disabled' end
  if not (ZexM and ZexM.GetNetworkVehicle and ZexM.GetVehicleOccupants) then return false, 'unavailable' end
  local no = unreachable(s.src, id, part)
  if no then return false, no end
  local name = part .. ':' .. ZexM.GetNetworkVehicle(id).key
  local car = ZEX.VehicleName(spawn)
  ZEX.RegisterStash(name, { label = ZEX.Text(part) .. (car and ' · ' .. car or ''), slots = setting.slots, weight = setting.weight })
  local ok, why = M.openStash(s, name)
  if not ok then return false, why end
  local o = I.Open[s.src]
  o.still = function() return not unreachable(s.src, id, part) end
  if part == 'trunk' and ZexM.SetVehicleDoor then
    ZexM.SetVehicleDoor(id, TRUNK_DOOR, true)
    o.closed = function()
      for _, other in pairs(I.Open) do if other.inv == o.inv then return end end   -- someone is still looking
      if ZexM.GetNetworkVehicle(id) then ZexM.SetVehicleDoor(id, TRUNK_DOOR, false) end
    end
  end
  I.Watch(s, o)
  TriggerEvent('zex:vehicleOpened', s.src, id, part)
  return true
end)

-- At the start of the server, never when only ZEX starts again: the trunks and the gloveboxes that nobody opened for
-- Config.VehicleDays days are erased, with their bags. Never the ones of zex_vehicles, nor of a vehicle that is in the
-- world. One without a date (written by an older ZEX) is dated today: its days begin now.
local function cleanVehicles()
  if not ZEX.ServerStart then return true end
  local D, now = ZEX.Database, os.time()
  local rows = D.Read("SELECT owner, data FROM zex_inventory WHERE owner LIKE 'stash:trunk:v%' OR owner LIKE 'stash:glovebox:v%'")
  local dates = rows and D.Read('SELECT owner, used_at FROM zex_vehicle_storage')
  local owned = dates and D.Read("SELECT vehicle_key FROM zex_vehicles WHERE vehicle_key <> ''")
  if not owned then return false end
  local kept, used, done, l = {}, {}, {}, {}
  for _, v in ipairs(owned) do kept[v.vehicle_key] = true end
  for _, v in pairs(ZexM and ZexM.GetNetworkVehicles and ZexM.GetNetworkVehicles() or {}) do if v.key then kept[v.key] = true end end
  for _, d in ipairs(dates) do used[d.owner] = d.used_at; rows[#rows + 1] = { owner = d.owner } end
  local limit = Config.VehicleDays > 0 and now - Config.VehicleDays * 86400 or 0
  for _, r in ipairs(rows) do
    local key = vehicleKey(r.owner)
    if key and not used[r.owner] then
      used[r.owner] = now
      l[#l + 1] = { DATE, { r.owner, now } }
    elseif key and not kept[key] and used[r.owner] < limit then
      local data = ZEX.ReadJson(r.data)
      if data and data.bag then l[#l + 1] = { 'DELETE FROM zex_inventory WHERE owner = ?', { 'bag:' .. tostring(data.bag) } } end
      if not done[r.owner] then
        done[r.owner] = true
        l[#l + 1] = { 'DELETE FROM zex_inventory WHERE owner = ?', { r.owner } }
        l[#l + 1] = { 'DELETE FROM zex_vehicle_storage WHERE owner = ?', { r.owner } }
      end
    end
  end
  for i = 1, #l, 200 do if not D.Transaction({ table.unpack(l, i, math.min(i + 199, #l)) }) then return false end end
  return true
end

-- At the start, once the database answers and before the players. false: try again.
function ZEX.Items.Restore() return cleanVehicles() and I.RestoreGround() end
