if not ZEX.Module('items') then return end
local Players, I, S = ZEX.Players, ZEX.Inventories, ZEX.Saving
local M = Players.Methods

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
  return { id = id, coords = d.at, turn = d.turn, moves = d.moves, shape = d.shape, by = d.by or 0, heading = d.heading, placed = d.placed, name = item.name, label = item.label, count = item.count, model = item.model, bag = item.data and item.data.bag and true or nil }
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
  local d, by = ground[id], I.Searcher(id)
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

-- Where a weapon that fell from a hand lies once it stopped rolling: { x, y, z }, how it is turned, and its model if the item has
-- none. Only the game that dropped it sees it roll. Never far from where it was dropped, nor above.
local AWAY, HIGH, ROLLS = 30.0, 10.0, 30000   -- metres; milliseconds after it was dropped
local function numbers(v)
  if type(v) ~= 'table' and type(v) ~= 'vector3' and type(v) ~= 'vector4' then return nil end
  local l = { x = v.x, y = v.y, z = v.z }
  for _, k in ipairs({ 'x', 'y', 'z' }) do
    if type(l[k]) ~= 'number' or l[k] ~= l[k] or math.abs(l[k]) > 1e6 then return nil end
  end
  return l
end
RegisterNetEvent('zex:dropLies', function(id, at, turn, shape)
  local src, d = source, ground[math.type(id) == 'integer' and id or 0]
  at, turn = numbers(at), numbers(turn)
  if not d or not at or not turn or d.by ~= src or d.placed or not d.weapon or GetGameTimer() - d.since > ROLLS then return end
  local x, y = at.x - d.from.x, at.y - d.from.y
  if x * x + y * y > AWAY * AWAY or at.z > d.from.z + HIGH then return end
  local was = d.instance .. ':' .. d.x .. ':' .. d.y
  squares[was][id] = nil
  if not next(squares[was]) then squares[was] = nil end
  total = total - 1
  d.at, d.turn, d.moves = at, turn, (d.moves or 0) + 1
  if not d.shape and math.type(shape) == 'integer' and not viewDrop(id).model then d.shape = shape end
  put(id, d)
  local new = viewDrop(id)
  for other, k in pairs(known) do if k.ids[id] then TriggerClientEvent('zex:drops', other, { new }, {}) end end
end, { debit = 8 })

AddEventHandler('zex:instanceRemoved', function(n)
  for _, id in ipairs(ZEX.Keys(ground)) do if ground[id].instance == n then removeDrop(id) end end
end)

-- Puts n items of this slot on the ground. placed: { x, y, z, heading }, it stays there. new: { name, data }, an item that comes from no slot.
local function lay(s, slot, n, placed, new)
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
  local ok, why
  if new then ok, why = I.Add(inv, new.name, n, new.data) else ok, why = I.Move(I.Of(s), slot or 0, inv, 1, n) end
  if not ok then I.Release(inv) return false, why end
  number = number + 1
  local data = inv.slots[1].data
  put(number, { inv = inv, at = { x = at.x, y = at.y, z = at.z }, from = { x = at.x, y = at.y, z = at.z }, by = s.src, since = GetGameTimer(), weapon = data and data.serial ~= nil, heading = placed and placed.heading, placed = placed and true or nil, owner = s.identifier, instance = ZEX.GetInstance(s.src) or 0,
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
M.dropItem = I.Here(function(s, slot, n) return lay(s, slot, n) end)
-- player.leaveItem('water', 1, { … }): a new item, on the ground in front of them instead of in their slots. True and its number, or false and why.
M.leaveItem = I.Here(I.Named(function(s, name, n, data)
  if I.IsCash(name) then return false, 'item' end
  return lay(s, nil, n or 1, nil, { name = name, data = data })
end))
-- player.placeItem(3, { x =, y =, z =, heading = }), or a vector3 or vector4: one item of this slot, there until someone takes it.
M.placeItem = I.Here(function(s, slot, at)
  local p = numbers(at)
  if not p then return false, 'position' end
  p.heading = tonumber(at.heading or at.w)
  return lay(s, slot, 1, p)
end)

-- slot, optional: an empty slot of the player. Else the first that fits.
M.pickupItem = I.Here(function(s, id, slot)
  local d = ground[id or 0]
  if not d then return false, 'gone' end
  if not canReach(s.src, d) then return false, 'far' end
  if (I.Searcher(id) or s.src) ~= s.src then return false, 'busy' end
  local was = viewDrop(id)
  local ok, why = I.Move(d.inv, 1, I.Of(s), not (slot and I.Of(s).slots[slot]) and slot or nil)
  if not ok then return false, why end
  removeDrop(id)
  TriggerEvent('zex:itemPicked', s.src, was)
  return true
end)

-- player.openDrop(id): searches a bag on the ground, like a stash, while they stay near it. One player at a time.
M.openDrop = I.Here(function(s, id)
  local d = ground[id or 0]
  if not d then return false, 'gone' end
  if not canReach(s.src, d) then return false, 'far' end
  local data = d.inv.slots[1].data
  local bag = data and data.bag and I.all['bag:' .. data.bag]
  if not bag then return false, 'stash' end
  if (I.Searcher(id) or s.src) ~= s.src then return false, 'busy' end
  M.closeStash(s)
  bag.label = viewDrop(id).label
  I.Watch(s, { inv = bag, at = d.at, drop = id, still = function() return ground[id] == d and canReach(s.src, d) and not ZEX.IsDead(s.src) end })
  TriggerClientEvent('zex:inventory', s.src, 'open', I.Content(bag))
  TriggerEvent('zex:dropOpened', s.src, id)
  return true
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
          json.encode({ run = ZEX.Run, data = c.data, at = d.at, heading = d.heading, turn = d.turn, moves = d.moves, shape = d.shape, placed = d.placed, owner = d.owner, instance = d.instance, stop = d.stop < math.huge and d.stop or nil }) } }
      end
    end
  end }
end)
local restored = false
function I.RestoreGround()
  local rows = ZEX.Database.Read("SELECT slot, item, count, data FROM zex_inventory WHERE owner = 'ground' ORDER BY slot")
  if not rows then return false end
  for _, l in ipairs(rows) do
    local d = ZEX.ReadJson(l.data)
    if not restored and d and d.run == ZEX.Run and not ground[l.slot] then
      local inv = I.New('drop:' .. l.slot, 'ground', 1, 0)
      inv.slots[1] = { item = l.item, count = l.count, data = d.data, rev = 0 }
      if not I.ReadBag(inv, inv.slots[1]) then I.Release(inv) return false end
      put(l.slot, { inv = inv, at = d.at, heading = d.heading, turn = d.turn, moves = d.moves, shape = d.shape, placed = d.placed, owner = d.owner, instance = d.instance or 0, stop = d.stop or math.huge })
      number = math.max(number, l.slot)
    end
  end
  restored = true
  if next(ground) then follow() end
  return #rows == 0 or ZEX.Database.Read("DELETE FROM zex_inventory WHERE owner = 'ground'") ~= nil
end

AddEventHandler('zex:playerDropped', function(src)
  known[src] = nil
  for _, d in pairs(ground) do if d.by == src then d.by = nil end end   -- the next one with this number is someone else
end)
-- An instance made with SixM.CreateInstance says nothing to ZEX when it closes. Its number never comes back, so what lay
-- there is lost. Asked for player 0: ZexM answers for the instance, and moves nobody.
local function closed(n)
  if n == 0 or ZEX.IsOurInstance(n) or not SixM.EnterInstance then return false end
  local ok, why = SixM.EnterInstance(n, 0)
  return not ok and why == 'this instance is closed'
end
CreateThread(function()
  while true do
    Wait(30000)
    local t, over = os.time(), {}
    for _, id in ipairs(ZEX.Keys(ground)) do
      local d = ground[id]
      if over[d.instance] == nil then over[d.instance] = closed(d.instance) end
      if over[d.instance] or t >= d.stop and not I.Searcher(id) then removeDrop(id) end
    end
  end
end)
