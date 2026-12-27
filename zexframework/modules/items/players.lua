-- The items of a player: what they carry, what their screen shows, using, giving. No window here: another resource shows
-- it with these functions and events. The player asks, the server checks and does it.
-- Then: ground.lua, stashes.lua, vehicles.lua, and server.lua for what the player asks from their game.
if not ZEX.Module('items') then return end
local Players, I, S = ZEX.Players, ZEX.Inventories, ZEX.Saving
local M = Players.Methods

local function inventory(s) return s.record.inventory end
I.Of = inventory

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
I.Open = open
-- Too far, or what was open leaves: it closes by itself.
function I.Watch(s, o)
  open[s.src] = o
  CreateThread(function()
    while open[s.src] == o do
      Wait(500)
      if open[s.src] == o and not o.still() then M.closeStash(s) end
    end
  end)
end
-- Who searches this bag on the ground.
function I.Searcher(id)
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
function I.Content(inv)
  return { label = inv.label, slots = inv.size, maxWeight = inv.maxWeight, weight = I.Weight(inv), items = I.View(inv) }
end
-- The player sees what is in the bags they carry: a new bag is sent whole, a bag that left is closed.
local carried = {}   -- player → { key of a bag = true }
I.Carried = carried
local function tellBags(src, inv)
  local was, now = carried[src] or {}, {}
  for _, c in pairs(inv.slots) do
    local bag = c.data and c.data.bag and I.all['bag:' .. c.data.bag]
    if bag then
      now[bag.key] = true
      if not was[bag.key] then TriggerClientEvent('zex:inventory', src, bag.key:sub(5), I.Content(bag)) end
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
  TriggerClientEvent('zex:inventory', s.src, 'player', I.Content(inventory(s)))
  carried[s.src] = nil
  tellBags(s.src, inventory(s))
end)

-- The player ----------------------------------------------------------------------------------------

-- For a function of the player: refused when they left.
local function here(f)
  return function(s, ...)
    if not M.isOnline(s) then return false, 'left' end
    return f(s, ...)
  end
end

-- An item is asked for by its name, or by its name in the game (ZEX.Items.Name).
local function named(f) return function(at, name, ...) return f(at, ZEX.Items.Name(name), ...) end end
I.Here, I.Named = here, named

-- player.addItem('water', 2, { … }): all, or nothing. Returns true, or false and why:
-- 'item', 'count', 'data', 'limit', 'weight', 'slots', 'bag', 'left'.
-- With the name of a money ('money'), it is addMoney: there is only one balance.
local WHY = { maximum = 'limit', money = 'missing', amount = 'count' }
M.addItem = here(named(function(s, name, n, data)
  local ok, why
  if I.IsCash(name) then
    if data ~= nil then return false, 'data' end
    ok, why = M.addAccountMoney(s, name, n or 1, 'item')
    why = WHY[why] or why
  else ok, why = I.Add(inventory(s), name, n, data) end
  if ok then TriggerEvent('zex:itemAdded', s.src, name, n or 1, ZEX.Copy(data)) end
  return ok, why
end))
-- player.removeItem('water', 1, slot): returns true, or false and 'missing'. Always check the result.
M.removeItem = here(named(function(s, name, n, slot)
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
end))
M.canCarryItem = here(named(function(s, name, n, data) return I.CanCarry(inventory(s), name, n, data) end))
M.getItemCount = named(function(s, name) return I.IsCash(name) and I.Held(inventory(s), name) or I.Count(inventory(s), name) end)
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
  TriggerClientEvent('zex:inventory', s.src, 'player', I.Content(inventory(s)))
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
  if not u then
    TriggerEvent('zex:itemNoUse', s.src, item)   -- cancelled: another script took care of it
    if WasEventCanceled() then return true end
    return false, 'no_use'
  end
  TriggerEvent('zex:itemUsed', s.src, item)
  CreateThread(function()
    local ok, err = pcall(u.f, s.src, item)
    if not ok then print(('^1item "%s" (%s): %s^7'):format(item.name, u.resource, tostring(err))) end
  end)
  return true
end)

-- Giving -------------------- ----------------------------------------------------------------------

function I.Near(src, at)
  local p = ZEX.GetPlayerCoords(src)
  return p ~= nil and at ~= nil and #(p - vector3(at.x, at.y, at.z)) <= Config.ItemDistance
end
function I.NearPlayer(src, other) return ZEX.SameInstance(src, other) and I.Near(src, ZEX.GetPlayerCoords(other)) end

M.giveItem = here(function(s, slot, id, n)
  local other = Players.Session(id)
  if not other or other == s then return false, 'player' end
  if not I.NearPlayer(s.src, other.src) then return false, 'far' end
  local item = I.View(inventory(s), slot or 0)
  local ok, why = I.Move(inventory(s), slot or 0, inventory(other), nil, n)
  if ok then TriggerEvent('zex:itemGiven', s.src, other.src, item.name, n or item.count, item.data) end
  return ok, why
end)
