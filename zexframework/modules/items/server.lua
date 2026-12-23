-- The items of the players, the stashes and the ground. No window here: another resource shows it with
-- these functions and events. The player asks, the server checks and does it.
if not ZEX.Module('items') then return end
local Players, I, S = ZEX.Players, ZEX.Inventories, ZEX.Saving
local M = Players.Methods

local function inventory(s) return s.record.inventory end

-- What a player can carry: the setting, or what a resource chose for them (kept with them).
local function maxWeight(r) return math.tointeger(r.meta.zex_weight) or math.floor(Config.ItemWeight) end

table.insert(Players.OnLoad, function(r)
  r.inventory = I.New('char:' .. r.id, 'player', math.floor(Config.ItemSlots), maxWeight(r), r)
  if not I.Read(r.inventory) then I.Release(r.inventory) return false end
  r.forgotten = function() I.Release(r.inventory) end   -- as long as the record: who comes back before it is written finds both
  return function() I.Settle(r.inventory) end
end)
-- The money: one balance, shown as an item.
function Players.OnBalance(r) if r.inventory then I.Settle(r.inventory) end end
function I.OnCash(inv, name, change, other)
  local s = inv.unit.session
  if s then Players.CashMoved(s, name, change, other.key) end
end
table.insert(Players.OnSave, function(r, l) I.Queries(r.inventory, l) end)

-- The open stash of a player: id → { inv, at, still, drop }
local open = {}
-- Too far, or what was open leaves: it closes by itself.
local function watch(s, o)
  open[s.src] = o
  CreateThread(function()
    while open[s.src] == o do
      Wait(500)
      if open[s.src] == o and not o.still() then M.closeStash(s) end
    end
  end)
end
-- Who searches this bag on the ground.
local function searcher(id)
  for src, o in pairs(open) do if o.drop == id then return src end end
end

-- The screen of the player --------------------------------------------------------------------------
--
-- The changed slots leave together, once per image.
local toSay = {}
local function watchers(inv)
  local l = {}
  for _, s in ipairs(Players.Sessions()) do
    local mine = inventory(s)
    if mine == inv then l[s.src] = 'player'
    elseif inv.parent == mine then l[s.src] = inv.key:sub(5)
    elseif open[s.src] and open[s.src].inv == inv then l[s.src] = 'open' end
  end
  return l
end
local function content(inv)
  return { label = inv.label, slots = inv.size, maxWeight = inv.maxWeight, weight = I.Weight(inv), items = I.View(inv) }
end
-- The player sees what is in the bags they carry: a new bag is sent whole, a bag that left is closed.
local carried = {}   -- player → { key of a bag = true }
local function tellBags(src, inv)
  local was, now = carried[src] or {}, {}
  for _, c in pairs(inv.slots) do
    local bag = c.data and c.data.bag and I.all['bag:' .. c.data.bag]
    if bag then
      now[bag.key] = true
      if not was[bag.key] then TriggerClientEvent('zex:inventory', src, bag.key:sub(5), content(bag)) end
    end
  end
  for key in pairs(was) do if not now[key] then TriggerClientEvent('zex:inventory', src, key:sub(5), nil) end end
  carried[src] = now
end
local function say()
  -- A slot was freed: money that had no slot can be shown.
  for _, inv in ipairs(ZEX.Keys(toSay)) do if inv.kind == 'player' then I.Settle(inv) end end
  local l = toSay
  toSay = {}
  for inv, changed in pairs(l) do
    for src, which in pairs(watchers(inv)) do
      local slots = {}
      for slot in pairs(changed) do slots[#slots + 1] = I.View(inv, slot) or { slot = slot, count = 0 } end
      TriggerClientEvent('zex:slots', src, which, slots, I.Weight(inv))
      if which == 'player' then tellBags(src, inv) end
    end
  end
end
function I.OnChange(inv, slot)
  if next(toSay) == nil then SetTimeout(0, say) end
  toSay[inv] = toSay[inv] or {}
  toSay[inv][slot] = true
  -- What is in a bag changes the weight of the slot that holds it.
  if inv.parent then
    for p, c in pairs(inv.parent.slots) do
      if c.data and 'bag:' .. tostring(c.data.bag) == inv.key then I.OnChange(inv.parent, p) end
    end
  end
end
table.insert(Players.OnClient, function(s)
  TriggerClientEvent('zex:inventory', s.src, 'player', content(inventory(s)))
  carried[s.src] = nil
  tellBags(s.src, inventory(s))
end)

-- The player ----------------------------------------------------------------------------------------

local function here(f)
  return function(s, ...)
    if not M.isOnline(s) then return false, 'left' end
    return f(s, ...)
  end
end

-- player.addItem('water', 2, { … }): all, or nothing. Returns true, or false and why:
-- 'item', 'count', 'data', 'limit', 'weight', 'slots', 'bag', 'left'.
-- With the name of a money ('money'), it is addMoney: there is only one balance.
local WHY = { maximum = 'limit', money = 'missing', amount = 'count' }
M.addItem = here(function(s, name, n, data)
  local ok, why
  if I.IsCash(name) then
    if data ~= nil then return false, 'data' end
    ok, why = M.addAccountMoney(s, name, n or 1, 'item')
    why = WHY[why] or why
  else ok, why = I.Add(inventory(s), name, n, data) end
  if ok then TriggerEvent('zex:itemAdded', s.src, name, n or 1, ZEX.Copy(data)) end
  return ok, why
end)
-- player.removeItem('water', 1, slot): returns true, or false and 'missing'. Always check the result.
M.removeItem = here(function(s, name, n, slot)
  local ok, why
  if I.IsCash(name) and not slot then
    ok, why = M.removeAccountMoney(s, name, n or 1, 'item')
    why = WHY[why] or why
  else
    ok, why = I.Remove(inventory(s), name, n, slot)
    if ok and I.IsCash(name) then Players.CashMoved(s, name, -(n or 1), 'item') end
  end
  if ok then TriggerEvent('zex:itemRemoved', s.src, name, n or 1) end
  return ok, why
end)
M.canCarryItem = here(function(s, name, n, data) return I.CanCarry(inventory(s), name, n, data) end)
function M.getItemCount(s, name) return I.IsCash(name) and I.Held(inventory(s), name) or I.Count(inventory(s), name) end
function M.getInventory(s) return I.View(inventory(s)) end
function M.getItem(s, slot) return I.View(inventory(s), slot or 0) end
M.setItemData = here(function(s, slot, data) return I.SetData(inventory(s), slot, data) end)
-- player.renameItem(3, 'Lunch'): another name for what is in this slot. nil or '': its own name again.
M.renameItem = here(function(s, slot, label)
  local c = inventory(s).slots[slot or 0]
  if not c then return false, 'empty' end
  if not Config.RenameItems or I.IsCash(c.item) then return false, 'rename' end
  if label ~= nil and type(label) ~= 'string' then return false, 'label' end
  label = ZEX.CleanText(label or '', 32):match('^%s*(.-)%s*$')
  local data = ZEX.Copy(c.data) or {}
  data.label = label ~= '' and label or nil
  local ok, why = I.SetData(inventory(s), slot, data)
  if ok then TriggerEvent('zex:itemRenamed', s.src, slot, c.item, data.label) end
  return ok, why
end)
function M.getWeight(s) return I.Weight(inventory(s)) end
function M.getMaxWeight(s) return inventory(s).maxWeight end
-- In grams; nil: Config.ItemWeight. What they already carry stays.
M.setMaxWeight = here(function(s, grams)
  if grams ~= nil and not (type(grams) == 'number' and math.tointeger(grams) and grams >= 0) then return false, 'count' end
  s.record.meta.zex_weight = grams
  inventory(s).maxWeight = maxWeight(s.record)
  S.Change(s.record)
  TriggerClientEvent('zex:inventory', s.src, 'player', content(inventory(s)))
  return true
end)

CreateThread(function()
  if not ZEX.Module('money') then return end
  for name, a in pairs(Config.Accounts) do
    if a.item then ZEX.RegisterItem(name, { label = Config.Accounts[name].label }) end
  end
end)

-- Using an item -------------------------------------------------------------------------------------

local uses = {}   -- name → { f, resource }

-- ZEX.RegisterUsableItem('water', function(source, item) … end). The item does not leave by itself: the
-- function calls removeItem('water', 1, item.slot) when it has worked.
ZEX.Publish('RegisterUsableItem', function(name, f)
  local who = GetInvokingResource() or GetCurrentResourceName()
  if uses[name] and uses[name].resource ~= who then
    print(('^1the item "%s" is already used by %s: %s cannot take it^7'):format(tostring(name), uses[name].resource, who))
    return false, 'taken'
  end
  uses[name] = { f = f, resource = who }
  return true
end)
AddEventHandler('onResourceStop', function(resource)
  for name, u in pairs(uses) do if u.resource == resource then uses[name] = nil end end
end)

M.useItem = here(function(s, slot)
  local item = I.View(inventory(s), slot or 0)
  if not item then return false, 'empty' end
  local u = uses[item.name]
  if not u then return false, 'no_use' end
  TriggerEvent('zex:itemUsed', s.src, item)
  CreateThread(function()
    local ok, err = pcall(u.f, s.src, item)
    if not ok then print(('^1item "%s" (%s): %s^7'):format(item.name, u.resource, tostring(err))) end
  end)
  return true
end)

-- Giving, dropping, picking up ----------------------------------------------------------------------

local function near(src, at)
  local p = ZEX.GetPlayerCoords(src)
  return p ~= nil and at ~= nil and #(p - vector3(at.x, at.y, at.z)) <= Config.ItemDistance
end
local function nearPlayer(src, other) return ZEX.SameInstance(src, other) and near(src, ZEX.GetPlayerCoords(other)) end

M.giveItem = here(function(s, slot, id, n)
  local other = Players.Session(id)
  if not other or other == s then return false, 'player' end
  if not nearPlayer(s.src, other.src) then return false, 'far' end
  local item = I.View(inventory(s), slot or 0)
  local ok, why = I.Move(inventory(s), slot or 0, inventory(other), nil, n)
  if ok then TriggerEvent('zex:itemGiven', s.src, other.src, item.name, n or item.count, item.data) end
  return ok, why
end)

-- The ground. A dropped item stays GroundMinutes minutes, a placed one until someone takes it; all are gone if the
-- server restarts, and kept if only ZEX does. A player only knows the items around them: the map is cut in squares of
-- 64 m, they get the ones of their square and of the eight around it, and only what changes. Each
-- instance has its own ground; what is on it is gone with the instance.
local SQUARE = 64.0
local ground, number, total = {}, 0, 0   -- number → { inv, at, stop, owner, instance, x, y }
local squares = {}                       -- 'instance:x:y' → { number = true }
local known = {}                         -- player → { x, y, instance, ids = { number = true } }
local following = false

local function squareOf(at) return math.floor(at.x / SQUARE), math.floor(at.y / SQUARE) end
-- From the place it was dropped, or anywhere below: dropped in the air, it lies on the ground under it.
local function canReach(src, d)
  local p = ZEX.GetPlayerCoords(src)
  if not p or ZEX.GetInstance(src) ~= d.instance then return false end
  return #(p - vector3(d.at.x, d.at.y, d.placed and d.at.z or math.min(d.at.z, p.z))) <= Config.ItemDistance
end
local function viewDrop(id)
  local d = ground[id]
  local item = I.View(d.inv, 1)
  return { id = id, coords = d.at, heading = d.heading, placed = d.placed, name = item.name, label = item.label, count = item.count, model = item.model, bag = item.data and item.data.bag and true or nil }
end

-- What this player must know now. fresh: they know nothing yet.
local function look(src, x, y, fresh)
  local instance = ZEX.GetInstance(src) or 0
  local was, ids, new, gone = known[src] and known[src].ids or {}, {}, {}, {}
  for i = x - 1, x + 1 do
    for j = y - 1, y + 1 do
      for id in pairs(squares[instance .. ':' .. i .. ':' .. j] or {}) do
        ids[id] = true
        if not was[id] then new[#new + 1] = viewDrop(id) end
      end
    end
  end
  for id in pairs(was) do if not ids[id] then gone[#gone + 1] = id end end
  known[src] = { x = x, y = y, instance = instance, ids = ids }
  if fresh or #new > 0 or #gone > 0 then TriggerClientEvent('zex:drops', src, new, gone, fresh) end
end
local function place(src)
  local at = next(ground) and ZEX.GetPlayerCoords(src)
  if at then return squareOf(at) end
end
-- Only while there is something on the ground: who changed square, or instance.
local function follow()
  if following then return end
  following = true
  CreateThread(function()
    while next(ground) do
      for _, s in ipairs(Players.Sessions()) do
        local x, y = place(s.src)
        local k = known[s.src]
        if x and k and (k.x ~= x or k.y ~= y or k.instance ~= ZEX.GetInstance(s.src)) then look(s.src, x, y) end
      end
      Wait(1000)
    end
    following = false
  end)
end
table.insert(Players.OnClient, function(s)
  known[s.src] = nil
  local x, y = place(s.src)
  look(s.src, x or 0, y or 0, true)
end)

local function removeDrop(id)
  local d, by = ground[id], searcher(id)
  if by then M.closeStash({ src = by }) end
  I.Release(d.inv)
  ground[id], total = nil, total - 1
  local name = d.instance .. ':' .. d.x .. ':' .. d.y
  squares[name][id] = nil
  if not next(squares[name]) then squares[name] = nil end
  TriggerEvent('zex:dropRemoved', id)
  for src, k in pairs(known) do
    if k.ids[id] then
      k.ids[id] = nil
      TriggerClientEvent('zex:drops', src, {}, { id })
    end
  end
end

-- On the map, and in its square.
local function put(id, d)
  d.x, d.y = squareOf(d.at)
  ground[id], total = d, total + 1
  local square = d.instance .. ':' .. d.x .. ':' .. d.y
  squares[square] = squares[square] or {}
  squares[square][id] = true
end

AddEventHandler('zex:instanceRemoved', function(n)
  for _, id in ipairs(ZEX.Keys(ground)) do if ground[id].instance == n then removeDrop(id) end end
end)

-- Puts n items of this slot on the ground. placed: { x, y, z, heading }, it stays there.
local function lay(s, slot, n, placed)
  local at, h = placed, nil
  if not at then at, h = ZEX.GetPlayerCoords(s.src) end
  if not at then return false, 'position' end
  if h then   -- in front of them
    h = math.rad(h)
    at = vector3(at.x - math.sin(h) * 0.7, at.y + math.cos(h) * 0.7, at.z)
  end
  if Config.GroundMax > 0 and total >= Config.GroundMax then return false, 'ground' end
  if Config.GroundMaxPlayer > 0 then
    local mine = 0
    for _, d in pairs(ground) do if d.owner == s.identifier then mine = mine + 1 end end
    if mine >= Config.GroundMaxPlayer then return false, 'ground' end
  end
  local inv = I.New('drop:' .. number + 1, 'ground', 1, 0)
  local ok, why = I.Move(inventory(s), slot or 0, inv, 1, n)
  if not ok then I.Release(inv) return false, why end
  number = number + 1
  put(number, { inv = inv, at = { x = at.x, y = at.y, z = at.z }, heading = placed and placed.heading, placed = placed and true or nil, owner = s.identifier, instance = ZEX.GetInstance(s.src) or 0,
    stop = Config.GroundMinutes > 0 and not placed and os.time() + Config.GroundMinutes * 60 or math.huge })
  local id = number
  local x, y, instance = ground[id].x, ground[id].y, ground[id].instance
  local d = viewDrop(id)
  TriggerEvent('zex:itemDropped', s.src, d)
  for _, other in ipairs(Players.Sessions()) do
    local k = known[other.src]
    if k then
      local ox, oy = place(other.src)
      if ox and (ox ~= k.x or oy ~= k.y or k.instance ~= ZEX.GetInstance(other.src)) then look(other.src, ox, oy)
      elseif k.instance == instance and math.abs(k.x - x) <= 1 and math.abs(k.y - y) <= 1 then
        k.ids[id] = true
        TriggerClientEvent('zex:drops', other.src, { d }, {})
      end
    end
  end
  follow()
  return true, id
end
M.dropItem = here(function(s, slot, n) return lay(s, slot, n) end)
-- player.placeItem(3, { x, y, z, heading }): one item of this slot, there until someone takes it.
M.placeItem = here(function(s, slot, at)
  if type(at) ~= 'table' or type(at.x) ~= 'number' or type(at.y) ~= 'number' or type(at.z) ~= 'number' then return false, 'position' end
  return lay(s, slot, 1, { x = at.x, y = at.y, z = at.z, heading = tonumber(at.heading) })
end)

-- slot, optional: an empty slot of the player. Else the first that fits.
M.pickupItem = here(function(s, id, slot)
  local d = ground[id or 0]
  if not d then return false, 'gone' end
  if not canReach(s.src, d) then return false, 'far' end
  if (searcher(id) or s.src) ~= s.src then return false, 'busy' end
  local was = viewDrop(id)
  local ok, why = I.Move(d.inv, 1, inventory(s), not (slot and inventory(s).slots[slot]) and slot or nil)
  if not ok then return false, why end
  removeDrop(id)
  TriggerEvent('zex:itemPicked', s.src, was)
  return true
end)

-- player.openDrop(id): searches a bag on the ground, like a stash, while they stay near it. One player at a time.
M.openDrop = here(function(s, id)
  local d = ground[id or 0]
  if not d then return false, 'gone' end
  if not canReach(s.src, d) then return false, 'far' end
  local data = d.inv.slots[1].data
  local bag = data and data.bag and I.all['bag:' .. data.bag]
  if not bag then return false, 'stash' end
  if (searcher(id) or s.src) ~= s.src then return false, 'busy' end
  M.closeStash(s)
  bag.label = viewDrop(id).label
  watch(s, { inv = bag, at = d.at, drop = id, still = function() return ground[id] == d and canReach(s.src, d) and not ZEX.IsDead(s.src) end })
  TriggerClientEvent('zex:inventory', s.src, 'open', content(bag))
  TriggerEvent('zex:dropOpened', s.src, id)
  return true
end)

-- player.openPlayer(id): searches another player, like a stash, while they stay close. The resource that calls it
-- decides who may: someone handcuffed, down, or who accepted.
M.openPlayer = here(function(s, id)
  local other = Players.Session(id)
  if not other or not other.record or other == s then return false, 'player' end
  local inv = inventory(other)
  local function still() return Players.Session(id) == other and other.record ~= nil and inventory(other) == inv and nearPlayer(s.src, id) and not ZEX.IsDead(s.src) end
  if not still() then return false, 'far' end
  M.closeStash(s)
  watch(s, { inv = inv, player = id, still = still })
  local c = content(inv)
  c.label = ZEX.PickText('zex_inventory', nil, 'search', other.name)
  TriggerClientEvent('zex:inventory', s.src, 'open', c)
  TriggerEvent('zex:playerSearched', s.src, id)
  return true
end)

-- For the resource that shows the items: { distance, trunk, glovebox }.
ZEX.Publish('GetItemSettings', function()
  return { distance = Config.ItemDistance, trunk = Config.VehicleTrunk.slots > 0, glovebox = Config.VehicleGlovebox.slots > 0 }
end)

ZEX.Publish('GetDrops', function()
  local l = {}
  for id in pairs(ground) do l[#l + 1] = viewDrop(id) end
  return l
end)

-- ZEX stops: what is on the ground is written with the rest (owner 'ground'). If the server still runs when ZEX starts
-- again, it is put back; else it is erased.
table.insert(S.BeforeStop, function()
  if not next(ground) then return end
  S.units.ground = { key = 'ground', rev = 1, written = 0, at = 0, queries = function(_, l)
    for id, d in pairs(ground) do
      local c = d.inv.slots[1]
      if not ZEX.IsInstance(d.instance) then   -- those of ZEX stop with it
        l[#l + 1] = { 'REPLACE INTO zex_inventory (owner, slot, item, count, data, rev) VALUES (?, ?, ?, ?, ?, 0)', { 'ground', id, c.item, c.count,
          json.encode({ run = ZEX.Run, data = c.data, at = d.at, heading = d.heading, placed = d.placed, owner = d.owner, instance = d.instance, stop = d.stop < math.huge and d.stop or nil }) } }
      end
    end
  end }
end)
local restored = false
local function restoreGround()
  local rows = ZEX.Database.Read("SELECT slot, item, count, data FROM zex_inventory WHERE owner = 'ground' ORDER BY slot")
  if not rows then return false end
  for _, l in ipairs(rows) do
    local d = ZEX.ReadJson(l.data)
    if not restored and d and d.run == ZEX.Run and not ground[l.slot] then
      local inv = I.New('drop:' .. l.slot, 'ground', 1, 0)
      inv.slots[1] = { item = l.item, count = l.count, data = d.data, rev = 0 }
      if not I.ReadBag(inv, inv.slots[1]) then I.Release(inv) return false end
      put(l.slot, { inv = inv, at = d.at, heading = d.heading, placed = d.placed, owner = d.owner, instance = d.instance or 0, stop = d.stop or math.huge })
      number = math.max(number, l.slot)
    end
  end
  restored = true
  if next(ground) then follow() end
  return #rows == 0 or ZEX.Database.Read("DELETE FROM zex_inventory WHERE owner = 'ground'") ~= nil
end

-- The stashes ---------------------------------------------------------------------------------------

local stashes = {}   -- name → { label, slots, weight }
local readings = {}
local MS, FS = {}, {}

-- ZEX.RegisterStash('agency', { label = 'Safe', slots = 50, weight = 100000 })
ZEX.Publish('RegisterStash', function(name, d)
  d = d or {}
  if type(name) ~= 'string' or not name:match('^[%w_%-:]+$') or #name > 56 or type(d) ~= 'table' then
    print(('^1%s: the stash "%s" is refused, its name must only have letters, digits, - and _^7'):format(GetInvokingResource() or 'zexframework', tostring(name)))
    return false, 'name'
  end
  stashes[name] = { label = tostring(d.label or name), slots = math.min(math.tointeger(d.slots) or 50, 200), weight = math.tointeger(d.weight) or 0 }
  local inv = I.all['stash:' .. name]
  if inv then inv.label, inv.size, inv.maxWeight = stashes[name].label, stashes[name].slots, stashes[name].weight end
  return true
end)

-- The key of the vehicle, for its trunk and its glovebox only: v and hexadecimal digits, as SixM writes them. The stash
-- of a script has another name. Their last use is dated in the database, to the nearest hour.
local DATE = 'REPLACE INTO zex_vehicle_storage (owner, used_at) VALUES (?, ?)'
local function vehicleKey(owner) return owner:match('^stash:trunk:(v%x+)$') or owner:match('^stash:glovebox:(v%x+)$') end
local function dateVehicle(inv, every)
  if inv.kind ~= 'stash' or not vehicleKey(inv.key) or (inv.seen or 0) - (inv.dated or 0) <= every then return end
  inv.dated = inv.seen
  S.Also(inv.unit, DATE, { inv.key, inv.seen })
end
table.insert(S.BeforeStop, function() for _, inv in pairs(I.all) do dateVehicle(inv, 0) end end)

-- Read from the database at the first request, released when nobody uses it any more.
local function openOne(name)
  local d, key = stashes[name], 'stash:' .. tostring(name)
  if not d then return nil, 'stash' end
  while readings[key] do Wait(0) end
  local inv = I.all[key]
  if not inv then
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
  inv.seen = os.time()
  dateVehicle(inv, 3600)
  return inv
end

function FS.name(c) return c.name end
for name, f in pairs({
  addItem = I.Add, removeItem = I.Remove, canCarryItem = I.CanCarry, getItemCount = I.Count,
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
M.openStash = here(function(s, name, at)
  local inv, why = openOne(name)
  if not inv then return false, why end
  if not M.isOnline(s) then return false, 'left' end
  if open[s.src] then M.closeStash(s) end
  open[s.src] = { inv = inv, at = at and { x = at.x, y = at.y, z = at.z } }
  TriggerClientEvent('zex:inventory', s.src, 'open', content(inv))
  return true
end)
function M.closeStash(s)
  local o = open[s.src]
  if not o then return false, 'stash' end
  open[s.src] = nil
  if o.closed then o.closed() end
  TriggerClientEvent('zex:inventory', s.src, 'open', nil)
  return true
end

-- The vehicles --------------------------------------------------------------------------------------
--
-- player.openVehicle(network id, 'trunk' or 'glovebox'). Each vehicle has its own two stashes, found
-- again with its key. Trunk: standing behind it, not locked, not moving. Glovebox: in the front seats.
local PARTS = { trunk = 'VehicleTrunk', glovebox = 'VehicleGlovebox' }
local TRUNK_DOOR = 5
-- The lock states of GTA VI that keep a player out. Not known yet (nil): open.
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
  local v = SixM.GetNetworkVehicle(id)
  if not v or not v.key then return 'vehicle' end
  if not ZEX.SameInstanceAsVehicle(src, id) then return 'far' end
  if part == 'glovebox' then
    local seats = SixM.GetVehicleOccupants(id) or {}
    return not (seats[0] == src or seats[1] == src) and 'far' or nil
  end
  if not behind(src, v) then return 'far' end
  if (v.speed or 0) > 1 then return 'moving' end
  if LOCKED[v.lock] then return 'locked' end
end

-- spawn: the name to spawn of the vehicle, from the game of the player. Only for the title.
M.openVehicle = here(function(s, id, part, spawn)
  local setting = PARTS[part] and Config[PARTS[part]]
  if not setting or math.type(id) ~= 'integer' then return false, 'vehicle' end
  if setting.slots == 0 then return false, 'disabled' end
  if not (SixM and SixM.GetNetworkVehicle and SixM.GetVehicleOccupants) then return false, 'unavailable' end
  local no = unreachable(s.src, id, part)
  if no then return false, no end
  local name = part .. ':' .. SixM.GetNetworkVehicle(id).key
  local car = ZEX.VehicleName(spawn)
  ZEX.RegisterStash(name, { label = ZEX.Text(part) .. (car and ' · ' .. car or ''), slots = setting.slots, weight = setting.weight })
  local ok, why = M.openStash(s, name)
  if not ok then return false, why end
  local o = open[s.src]
  o.still = function() return not unreachable(s.src, id, part) end
  if part == 'trunk' and SixM.SetVehicleDoor then
    SixM.SetVehicleDoor(id, TRUNK_DOOR, true)
    o.closed = function()
      for _, other in pairs(open) do if other.inv == o.inv then return end end   -- someone is still looking
      if SixM.GetNetworkVehicle(id) then SixM.SetVehicleDoor(id, TRUNK_DOOR, false) end
    end
  end
  watch(s, o)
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
  for _, v in pairs(SixM and SixM.GetNetworkVehicles and SixM.GetNetworkVehicles() or {}) do if v.key then kept[v.key] = true end end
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
function ZEX.Items.Restore() return cleanVehicles() and restoreGround() end

-- Moving --------------------------------------------------------------------------------------------
--
-- From where and to where: 'player', 'open' (the open stash), or the number of a bag they carry.
local function find(s, which)
  if which == 'player' then return inventory(s) end
  if which == 'open' then
    local o = open[s.src]
    if not o then return nil, 'stash' end
    if o.at and not near(s.src, o.at) or o.still and not o.still() then M.closeStash(s) return nil, 'far' end
    o.inv.seen = os.time()
    return o.inv
  end
  local bag = type(which) == 'string' and I.all['bag:' .. which]
  if bag and (bag.parent == inventory(s) or open[s.src] and bag.parent == find(s, 'open')) then return bag end
  return nil, 'bag'
end

-- player.moveItem('player', 3, 'open', nil, 2): 2 items of slot 3 to the open stash.
M.moveItem = here(function(s, from, slot, to, toSlot, n)
  local a, no = find(s, from)
  if not a then return false, no end
  local b, no2 = find(s, to)
  if not b then return false, no2 end
  local ok, why = I.Move(a, slot or 0, b, toSlot, n)
  if ok and a ~= b then
    TriggerEvent('zex:itemMoved', s.src, a.key, b.key)
    local o = open[s.src]
    if o and o.player and (from == 'open' or to == 'open') then TriggerEvent('zex:itemMoved', o.player, a.key, b.key) end   -- theirs changed too
  end
  return ok, why
end)

-- What the player asks from their game. Everything is checked above, as for a resource. And their hands must be
-- free: a resource can still search or move the items of a player who is down or handcuffed.
local dropped = {}   -- player → when they last dropped something: no more than four a second
for name, method in pairs({ move = 'moveItem', give = 'giveItem', drop = 'dropItem', pickup = 'pickupItem', use = 'useItem', rename = 'renameItem', vehicle = 'openVehicle', open = 'openDrop', close = 'closeStash' }) do
  ZEX.RegisterServerCallback('zex:items:' .. name, function(src, ...)
    local s = Players.Session(src)
    if not s or not s.record then return false, 'loading' end
    if name ~= 'close' and (ZEX.IsDead(src) or M.isCuffed(s)) then return false, M.isCuffed(s) and 'cuffed' or 'dead' end
    if name == 'drop' then
      if GetGameTimer() - (dropped[src] or -1000) < 250 then return false, 'fast' end
      dropped[src] = GetGameTimer()
    end
    return M[method](s, ...)
  end)
end

-- Cleaning ------------------------------------------------------------------------------------------

-- Leaving, or changing character: what was open closes.
local function closeOpen(src)
  local o = open[src]
  open[src], carried[src] = nil, nil
  if o and o.closed then o.closed() end
end
AddEventHandler('zex:characterLeaving', closeOpen)
AddEventHandler('zex:playerDropped', function(src)
  closeOpen(src)
  known[src], dropped[src] = nil, nil
  -- Their bags are written with their record, and leave the memory with it.
  local s = Players.Session(src)
  for _, u in ipairs(s and I.Unwritten(inventory(s)) or {}) do S.Link(s.record, u) S.Plan(s.record, 0) end
end)

CreateThread(function()
  while true do
    Wait(30000)
    local t = os.time()
    for _, id in ipairs(ZEX.Keys(ground)) do if t >= ground[id].stop and not searcher(id) then removeDrop(id) end end
    local used = {}
    for _, o in pairs(open) do used[o.inv] = true end
    for _, inv in pairs(ZEX.List(I.all)) do
      dateVehicle(inv, 3600)
      if inv.kind == 'stash' and not used[inv] and t - (inv.seen or 0) > 60 and #I.Unwritten(inv) == 0 then I.Release(inv) end
    end
  end
end)
