if not ZEX.Module('items') then return end
local Players, I, S = ZEX.Players, ZEX.Inventories, ZEX.Saving
local M = Players.Methods

-- The stashes ---------------------------------------------------------------------------------------

local stashes = {}   -- name → { label, slots, weight }
local readings = {}
local MS, FS = {}, {}
ZEX.Publish('HasStashes', function() return true end)   -- false and why with another inventory that cannot open one

-- ZEX.RegisterStash('agency', { label = 'Safe', slots = 50, weight = 100000 })
-- temporary = true: never in the database, a restart empties it. Then also: minutes, how long an item stays (0: until it is
-- closed); refused = { 'id_card' }; put = false or take = false. It never takes a bag.
ZEX.Publish('RegisterStash', function(name, d)
  d = d or {}
  if type(name) ~= 'string' or not name:match('^[%w_%-:]+$') or #name > 56 or type(d) ~= 'table' then
    print(('^1%s: the stash "%s" is refused, its name must only have letters, digits, - and _^7'):format(GetInvokingResource() or 'zexframework', tostring(name)))
    return false, 'name'
  end
  stashes[name] = { label = tostring(d.label or name), slots = math.min(math.tointeger(d.slots) or 50, 200), weight = math.tointeger(d.weight) or 0 }
  if d.temporary then
    local refused = {}
    for _, item in ipairs(type(d.refused) == 'table' and d.refused or {}) do refused[ZEX.Items.Name(item)] = true end
    stashes[name].temporary = { put = d.put, take = d.take, refused = refused, ms = (tonumber(d.minutes) or math.huge) * 60000 }
  end
  local inv = I.all['stash:' .. name]
  if inv then inv.label, inv.size, inv.maxWeight, inv.temporary = stashes[name].label, stashes[name].slots, stashes[name].weight, inv.temporary and stashes[name].temporary end
  return true
end)

-- A temporary stash: what stayed too long leaves it.
local function inUse(inv) for _, o in pairs(I.Open) do if o.inv == inv then return true end end end
local function expire(inv)
  local t, ms = GetGameTimer(), inv.temporary.ms
  if ms == 0 and inUse(inv) then return end
  for _, slot in ipairs(ZEX.Keys(inv.slots)) do
    local c = inv.slots[slot]
    if t - c.since >= ms then I.Remove(inv, c.item, c.count, slot) end
  end
end

-- Read from the database at the first request, released when nobody uses it any more.
local function openOne(name)
  local d, key = stashes[name], 'stash:' .. tostring(name)
  if not d then return nil, 'stash' end
  while readings[key] do Wait(0) end
  local inv = I.all[key]
  if not inv and d.temporary then
    inv = I.New(key, 'stash', d.slots, d.weight)
    inv.label, inv.temporary = d.label, d.temporary
  elseif not inv then
    if not ZEX.Database.ready then return nil, 'database' end
    readings[key] = true
    -- An old writing is going on: wait for it to be in the database before reading again.
    local stop = GetGameTimer() + 10000
    while S.units[key] and GetGameTimer() < stop do S.Write(S.units[key]) Wait(50) end
    inv = not S.units[key] and I.New(key, 'stash', d.slots, d.weight) or nil
    if inv then
      inv.label, inv.keep = d.label, function() return I.all[key] == inv end
      S.units[key] = inv.unit
      if not I.Read(inv) then I.Release(inv); inv = nil end
    end
    readings[key] = nil
    if not inv then return nil, 'database' end
  end
  if inv.temporary then expire(inv) end
  inv.seen = os.time()
  I.DateVehicle(inv, 3600)
  return inv
end

function FS.name(c) return c.name end
for name, f in pairs({
  addItem = I.Named(I.Add), removeItem = I.Named(I.Remove), canCarryItem = I.Named(I.CanCarry), getItemCount = I.Named(I.Count),
  getInventory = I.View, getItem = I.View, setItemData = I.SetData, getWeight = I.Weight,
}) do
  MS[name] = function(c, ...)
    local inv, why = openOne(c.name)
    if not inv then return false, why end
    return f(inv, ...)
  end
end

-- ZEX.GetStash('agency'): the same functions as the player (addItem, removeItem, getInventory…).
-- To call in a thread.
ZEX.Publish('GetStash', function(name)
  if not openOne(name) then return nil end
  return ZEX.Protect({ name = name }, FS, MS)
end)

-- player.openStash('agency', coords): the player can take and put, as long as they stay near coords.
-- The resource must first check that they are allowed (ZEX.HasAccess).
M.openStash = I.Here(function(s, name, at)
  local inv, why = openOne(name)
  if not inv then return false, why end
  if not M.isOnline(s) then return false, 'left' end
  if I.Open[s.src] then M.closeStash(s) end
  I.Open[s.src] = { inv = inv, at = at and { x = at.x, y = at.y, z = at.z } }
  TriggerClientEvent('zex:inventory', s.src, 'open', I.Content(inv))
  return true
end)
function M.closeStash(s)
  local o = I.Open[s.src]
  if not o then return false, 'stash' end
  I.Open[s.src] = nil
  if o.closed then o.closed() end
  TriggerClientEvent('zex:inventory', s.src, 'open', nil)
  return true
end

-- player.openPlayer(id): searches another player, like a stash, while they stay close. The resource that calls it
-- decides who may: someone handcuffed, down, or who accepted.
M.openPlayer = I.Here(function(s, id)
  local other = Players.Session(id)
  if not other or not other.record or other == s then return false, 'player' end
  local inv = I.Of(other)
  local function still() return Players.Session(id) == other and other.record ~= nil and I.Of(other) == inv and I.NearPlayer(s.src, id) and not ZEX.IsDead(s.src) end
  if not still() then return false, 'far' end
  M.closeStash(s)
  I.Watch(s, { inv = inv, player = id, still = still })
  local c = I.Content(inv)
  c.label = ZEX.PickText('zex_inventory', nil, 'search', other.name)
  TriggerClientEvent('zex:inventory', s.src, 'open', c)
  TriggerEvent('zex:playerSearched', s.src, id)
  return true
end)

-- A stash nobody uses leaves the memory, once written.
CreateThread(function()
  while true do
    Wait(30000)
    local t, used = os.time(), {}
    for _, o in pairs(I.Open) do used[o.inv] = true end
    for _, inv in pairs(ZEX.List(I.all)) do
      I.DateVehicle(inv, 3600)
      if inv.temporary then
        expire(inv)
        if not used[inv] and not next(inv.slots) then I.Release(inv) end
      elseif inv.kind == 'stash' and not used[inv] and t - (inv.seen or 0) > 60 and #I.Unwritten(inv) == 0 then I.Release(inv) end
    end
  end
end)
