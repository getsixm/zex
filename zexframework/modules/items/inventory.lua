-- The inventories: a player, a stash, a bag, an item on the ground. The same slots, the same rules.
--
-- Checking and changing are done in one go, without ever pausing. An action is done completely or not
-- at all. A slot: { item, count, data, rev }. An inventory:
--   { key, kind = 'player' | 'stash' | 'bag' | 'ground', size, maxWeight, slots, parent (a bag), unit }
if not ZEX.Module('items') then return end
local Items, Database, S = ZEX.Items, ZEX.Database, ZEX.Saving
local I = { all = {} }   -- key → inventory in memory
ZEX.Inventories = I

local function def(name) return Items.list[name] end

-- The money a player carries is an item: the account "money", and any account with item = true. Its
-- balance is what they hold. These slots only show it, and moving them moves the balance.
local FIRST = 6   -- the first slots stay free for what the player uses in a hurry
function I.IsCash(name)
  local a = ZEX.Module('money') and Config.Accounts[name]
  return a and a.item or false
end

local function same(a, b)
  if type(a) ~= type(b) then return false end
  if type(a) ~= 'table' then return a == b end
  for k, v in pairs(a) do if not same(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

local function slotWeight(c)
  local d, bag = def(c.item), c.data and c.data.bag and I.all['bag:' .. c.data.bag]
  return (d and d.weight or 0) * c.count + (bag and I.Weight(bag) or 0)
end
function I.Weight(inv)
  local n = 0
  for _, c in pairs(inv.slots) do n = n + slotWeight(c) end
  return n
end
-- The player or the stash that carries this bag; itself otherwise.
local function carrier(inv) return inv.parent or inv end

function I.Count(inv, name)
  local n = 0
  for _, c in pairs(inv.slots) do if c.item == name then n = n + c.count end end
  return n
end

-- A change of slot, kept for the database and for the screen of the player.
local function put(inv, slot, content)
  local rev = S.Change(inv.unit)
  if content then content.rev = rev end
  if content and inv.temporary then content.since = GetGameTimer() end
  inv.slots[slot], inv.emptied[slot] = content, not content and rev or nil
  if content and content.data and content.data.bag then
    local bag = I.all['bag:' .. content.data.bag]
    if bag then bag.parent = inv end
  end
  if I.OnChange then I.OnChange(inv, slot) end
end

-- The slots of this inventory that changed since the last writing.
local function queries(inv, l)
  if inv.kind == 'ground' or inv.temporary then return end
  local written = inv.unit.written
  local function line(slot, rev, item, n, data)
    l[#l + 1] = { [[INSERT INTO zex_inventory (owner, slot, item, count, data, rev) VALUES (?, ?, ?, ?, ?, ?)
      ON DUPLICATE KEY UPDATE item = IF(VALUES(rev) >= rev, VALUES(item), item), count = IF(VALUES(rev) >= rev, VALUES(count), count),
      data = IF(VALUES(rev) >= rev, VALUES(data), data), rev = GREATEST(rev, VALUES(rev))]],
      { inv.key, slot, item, n, data and json.encode(data) or '', rev } }
  end
  for slot, c in pairs(inv.slots) do if c.rev > written then line(slot, c.rev, c.item, c.count, c.data) end end
  for slot, rev in pairs(inv.emptied) do if rev > written then line(slot, rev, '', 0) end end
end
I.Queries = queries

function I.New(key, kind, size, maxWeight, unit)
  local inv = { key = key, kind = kind, size = size, maxWeight = maxWeight, slots = {}, emptied = {} }
  -- A player writes their slots with their record. A stash or a bag is a unit of its own.
  inv.unit = unit or {
    key = key, rev = 0, written = 0, queries = function(_, l) queries(inv, l) end,
    keep = function() return inv.keep and inv.keep() or inv.parent ~= nil and I.all[inv.parent.key] == inv.parent end,
  }
  I.all[key] = inv
  return inv
end

-- The bag of this slot, read with what it holds. Returns false if the database did not answer.
function I.ReadBag(inv, c)
  local key = c.data and c.data.bag and 'bag:' .. c.data.bag
  if not key then return true end
  if I.all[key] then I.all[key].parent = inv return true end
  if inv.kind == 'bag' then return true end
  local d = def(c.item)
  local bag = I.New(key, 'bag', d and d.bag and d.bag.slots or 200, d and d.bag and d.bag.weight or 0)
  bag.parent = inv
  S.units[key] = bag.unit
  return I.Read(bag)
end

-- Reads the slots in the database, and the bags they hold. Returns false if it did not answer.
function I.Read(inv)
  local rows = Database.Read('SELECT slot, item, count, data, rev FROM zex_inventory WHERE owner = ?', { inv.key })
  if not rows then return false end
  local u = inv.unit
  for _, l in ipairs(rows) do
    if l.rev > u.rev then u.rev = l.rev end
    if l.count > 0 then
      local c = { item = l.item, count = l.count, data = ZEX.ReadJson(l.data), rev = l.rev }
      if not I.ReadBag(inv, c) then return false end
      inv.slots[l.slot] = c
    end
  end
  if inv.kind ~= 'player' then u.written = u.rev end   -- a player: their record does it, once all is read
  return true
end

-- The units of this inventory and of its bags that are not in the database yet.
function I.Unwritten(inv)
  local l = {}
  if inv.unit.written < inv.unit.rev then l[1] = inv.unit end
  for _, bag in pairs(I.all) do if bag.parent == inv and bag.unit.written < bag.unit.rev then l[#l + 1] = bag.unit end end
  return l
end

-- Leaves the memory, with its bags. Read again before all is written, it would come back as it was before.
function I.Release(inv)
  if I.all[inv.key] ~= inv then return end
  I.all[inv.key] = nil
  for _, bag in pairs(ZEX.List(I.all)) do
    if bag.parent == inv then I.all[bag.key] = nil; S.Forget(bag.unit) end
  end
  S.Forget(inv.unit)
end

-- A number of bag that nobody else has.
local lastBag = 0
local function newBag()
  lastBag = lastBag + 1
  return ('%x%03x%04x'):format(os.time(), lastBag % 4096, math.random(0, 65535))
end

-- The rules -----------------------------------------------------------------------------------------

-- n more items here: nil if it is allowed, else 'bag', 'limit' or 'weight'.
-- from: the inventory they come from; minus: the weight that leaves in the other direction.
local function forbidden(inv, name, n, data, from, minus)
  local d = def(name)
  if inv.kind == 'ground' then return nil end
  local own = inv.temporary   -- what this stash does not take, or does not give back
  if own and from ~= inv and (own.put == false or own.refused[name] or d and d.bag or data and data.bag) then return 'refused' end
  if from and from ~= inv and from.temporary and from.temporary.take == false then return 'refused' end
  if inv.kind == 'bag' and (d and d.bag or data and data.bag) then return 'bag' end
  if inv.kind == 'player' and from ~= inv and I.IsCash(name) and I.Held(inv, name) + n > Config.MaxMoney then return 'limit' end
  local c = carrier(inv)
  local sameCarrier = from and carrier(from) == c
  if not sameCarrier and c.kind == 'player' and d and d.max > 0 then
    local has = I.Count(c, name)
    for _, bag in pairs(I.all) do if bag.parent == c then has = has + I.Count(bag, name) end end
    if has + n > d.max then return 'limit' end
  end
  local weight = slotWeight({ item = name, count = n, data = data }) - (minus or 0)
  if from ~= inv and inv.kind == 'bag' and inv.maxWeight > 0 and I.Weight(inv) + weight > inv.maxWeight then return 'weight' end
  if not sameCarrier and c.maxWeight > 0 and I.Weight(c) + weight > c.maxWeight then return 'weight' end
end

-- Where to put n items: { { slot, count } }, first on the same ones, then in the empty slots. nil and
-- what fits if there is not enough room.
local function arrange(inv, name, n, data)
  local d, l = def(name), {}
  local stack = d and (d.bag and 1 or d.stack) or 0
  for slot = 1, inv.size do
    local c = inv.slots[slot]
    if c and c.item == name and same(c.data, data) and (stack == 0 or c.count < stack) then
      local here = stack == 0 and n or math.min(n, stack - c.count)
      l[#l + 1], n = { slot, here }, n - here
      if n == 0 then return l end
    end
  end
  local skip = I.IsCash(name) and math.min(FIRST, inv.size) - 1 or 0
  for i = 1, inv.size do
    local slot = (i - 1 + skip) % inv.size + 1
    if not inv.slots[slot] then
      local here = stack == 0 and n or math.min(n, stack)
      l[#l + 1], n = { slot, here }, n - here
      if n == 0 then return l end
    end
  end
  return nil, l
end

local function addTo(inv, slot, name, n, data)
  local c = inv.slots[slot]
  put(inv, slot, { item = name, count = (c and c.count or 0) + n, data = data })
end
local function takeFrom(inv, slot, n)
  local c = inv.slots[slot]
  put(inv, slot, c.count > n and { item = c.item, count = c.count - n, data = c.data } or nil)
end

local function counted(n, name)
  n = type(n) == 'number' and math.tointeger(n)
  return n and n >= 1 and n <= (I.IsCash(name) and Config.MaxMoney or 1000000) and n or nil
end

-- nil and why, or the count and a safe copy of the data.
local function check(name, n, data)
  if not def(name) then return nil, 'item' end
  n = counted(n == nil and 1 or n, name)
  if not n then return nil, 'count' end
  if data ~= nil and I.IsCash(name) then return nil, 'data' end
  if data ~= nil then
    data = type(data) == 'table' and ZEX.Storable(data)
    if not data or #json.encode(data) > 4000 then return nil, 'data' end
    if next(data) == nil then data = nil end
  end
  return n, data
end

-- What a player holds of this money: their balance.
function I.Held(inv, name) return inv.unit.accounts[name].balance end

-- The slots of money follow the balance. Without a free slot, the rest is shown when one is free.
function I.Settle(inv)
  if not ZEX.Module('money') then return end
  for name in pairs(Config.Accounts) do
    if I.IsCash(name) and def(name) then
      local more = I.Held(inv, name) - I.Count(inv, name)
      if more > 0 then
        local all, part = arrange(inv, name, more)
        for _, p in ipairs(all or part) do addTo(inv, p[1], name, p[2]) end
      elseif more < 0 then I.Remove(inv, name, -more) end
    end
  end
end

function I.CanCarry(inv, name, n, data)
  local clean
  n, clean = check(name, n, data)
  if not n then return false, clean end
  local no = forbidden(inv, name, n, clean)
  if no then return false, no end
  if not arrange(inv, name, n, clean) then return false, 'slots' end
  return true
end

-- All, or nothing. Returns true, or false and why: 'item', 'count', 'data', 'limit', 'weight', 'slots', 'bag'.
function I.Add(inv, name, n, data)
  local ok, why = I.CanCarry(inv, name, n, data)
  if not ok then return false, why end
  n, data = check(name, n, data)
  local bag = def(name).bag
  for _, p in ipairs(arrange(inv, name, n, data)) do
    local own = ZEX.Copy(data)
    if bag then
      own = own or {}
      own.bag = newBag()
      local b = I.New('bag:' .. own.bag, 'bag', bag.slots, bag.weight)
      b.parent = inv
      S.units[b.key] = b.unit
    end
    addTo(inv, p[1], name, p[2], own)
  end
  return true
end

-- slot, optional: take from this slot only. Returns true, or false and 'missing'.
function I.Remove(inv, name, n, slot)
  n = counted(n == nil and 1 or n, name)
  if not n then return false, 'count' end
  local has = slot and (inv.slots[slot] and inv.slots[slot].item == name and inv.slots[slot].count or 0) or I.Count(inv, name)
  if has < n then return false, 'missing' end
  for p = slot or inv.size, slot or 1, -1 do
    local c = inv.slots[p]
    if c and c.item == name then
      local here = math.min(n, c.count)
      takeFrom(inv, p, here)
      n = n - here
      if n == 0 then break end
    end
  end
  return true
end

-- Changes the data of a slot (wear, serial number…). The number of a bag does not change.
function I.SetData(inv, slot, data)
  local c = inv.slots[slot]
  if not c then return false, 'empty' end
  local n, clean = check(c.item, c.count, data or {})
  if not n then return false, clean end
  if c.data and c.data.bag then clean = clean or {}; clean.bag = c.data.bag elseif clean then clean.bag = nil end
  put(inv, slot, { item = c.item, count = c.count, data = clean })
  return true
end

-- From slot pa of `a` to slot pb of `b` (nil: the first that fits). n nil: all.
-- Two different items are swapped. Returns true, or false and why.
function I.Move(a, pa, b, pb, n)
  local c = a.slots[pa]
  if not c then return false, 'empty' end
  n = n == nil and c.count or counted(n, c.item)
  if not n or n > c.count then return false, 'count' end
  if a == b and pa == pb then return false, 'slot' end
  if pb ~= nil and (math.type(pb) ~= 'integer' or pb < 1 or pb > b.size) then return false, 'slot' end
  local item, data, d = c.item, c.data, pb and b.slots[pb]
  local back, backCount = d and d.item, d and d.count   -- what comes back if the two are swapped
  local f = def(item)
  local stack = f and (f.bag and 1 or f.stack) or 0

  if not d or (d.item == item and same(d.data, data) and (stack == 0 or d.count + n <= stack)) then
    local no = forbidden(b, item, n, data, a)
    if no then return false, no end
    local l = pb and { { pb, n } } or arrange(b, item, n, data)
    if not l then return false, 'slots' end
    back = nil
    takeFrom(a, pa, n)
    for _, p in ipairs(l) do addTo(b, p[1], item, p[2], data) end
  else
    if n ~= c.count then return false, 'slot' end
    local no = forbidden(b, item, n, data, a, slotWeight(d)) or forbidden(a, d.item, d.count, d.data, b, slotWeight(c))
    if no then return false, no end
    put(a, pa, { item = d.item, count = d.count, data = d.data })
    put(b, pb, { item = item, count = c.count, data = data })
  end
  if a.kind ~= 'ground' and b.kind ~= 'ground' and not a.temporary and not b.temporary then S.Link(a.unit, b.unit) end
  if a ~= b then
    I.Pass(a, item, -n, b) I.Pass(b, item, n, a)
    if back then I.Pass(a, back, backCount, b) I.Pass(b, back, -backCount, a) end
  end
  return true
end
-- Money that left or reached the slots of a player: their balance follows.
function I.Pass(inv, name, change, other)
  if inv.kind == 'player' and I.IsCash(name) and I.OnCash then I.OnCash(inv, name, change, other) end
end

-- What a resource receives: { [1] = { name, label, count, data, slot, weight, model } }
function I.View(inv, slot)
  local function one(p, c)
    local d = def(c.item)
    return { slot = p, name = c.item, label = c.data and type(c.data.label) == 'string' and c.data.label or d and d.label or c.item, count = c.count, data = ZEX.Copy(c.data), weight = slotWeight(c), model = d and d.model }
  end
  if slot then return inv.slots[slot] and one(slot, inv.slots[slot]) or nil end
  local l = {}
  for p, c in pairs(inv.slots) do l[#l + 1] = one(p, c) end
  table.sort(l, function(x, y) return x.slot < y.slot end)
  return l
end
