-- The register of items: their name, weight and limit. No item is ready: other resources add their
-- own, or you write them in the table zex_items.
--
--   ZEX.RegisterItem('water', { label = 'Bottle of water', weight = 500 })
--   ZEX.RegisterItem('backpack', { label = 'Backpack', weight = 800, bag = { slots = 10, weight = 10000 } })
--
-- label: its name. Nothing: the one of locales (its part "items"), in the language of the server.
-- weight: grams. max: the most a player can have. stack: the most per slot. model: the game model, for
-- the resource that puts it on the ground or in the hand. 0 or nothing: no limit.
-- The first time, the item is written in zex_items. Then the database wins: change a weight there,
-- then /zexreload. Its model stays empty there: the one of the resource, until you write another. Players keep an item even if its resource is removed.
local Database = ZEX.Database
local I = { list = {} }
ZEX.Items = I
local requests, count = {}, 0   -- written in the database at the next reading

local function whole(n, max) n = type(n) == 'number' and math.tointeger(n) return n and n >= 0 and n <= (max or 1000000000) and n or nil end

-- An empty label in the database: the name is read in the language of the server.
local function labelOf(name, label)
  return ZEX.OwnerItemText(name) or label ~= '' and label or ZEX.ItemText(name) or name
end

-- Before 0.7, the name was written in the language of the first start: those rows become empty, once.
-- A name changed by the owner in the database stays.
local before
local function shipped(name, label)
  before = before or { ZEX.ReadLanguage('en'), ZEX.ReadLanguage('fr') }
  for _, l in ipairs(before) do
    if l.items and label == l.items[name] or l.zexframework and label == l.zexframework['account_' .. name] then return true end
  end
  return false
end

function I.Reload()
  local l, at = {}, count
  for _, d in pairs(requests) do
    l[#l + 1] = { 'INSERT IGNORE INTO zex_items (name, label, weight, max_count, stack, model, bag_slots, bag_weight) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      { d.name, d.label, d.weight, d.max, d.stack, '', d.bag and d.bag.slots or 0, d.bag and d.bag.weight or 0 } }
  end
  if #l > 0 and not Database.Transaction(l) then return false end
  local rows = Database.Read('SELECT name, label, weight, max_count, stack, model, bag_slots, bag_weight FROM zex_items')
  if not rows then return false end
  if at ~= count then return I.Reload() end   -- a request came during the reading
  local new, old = {}, {}
  for _, i in ipairs(rows) do
    if i.label ~= '' and requests[i.name] and requests[i.name].label == '' and shipped(i.name, i.label) then
      old[#old + 1] = { "UPDATE zex_items SET label = '' WHERE name = ?", { i.name } }
      i.label = ''
    end
    new[i.name] = {
      name = i.name, label = labelOf(i.name, i.label), weight = whole(i.weight) or 0, max = whole(i.max_count) or 0, stack = whole(i.stack) or 0,
      model = i.model ~= '' and i.model or requests[i.name] and requests[i.name].model or nil,
      bag = (whole(i.bag_slots) or 0) > 0 and { slots = math.min(i.bag_slots, 200), weight = whole(i.bag_weight) or 0 } or nil,
    }
  end
  I.list, before = new, nil
  if #old > 0 then Database.Transaction(old) end
  return true
end

if not ZEX.Module('items') then
  local theirs, said, off = Config.Resources.Inventory, {}, nil
  local function say(text)
    if not said[text] then said[text] = true; print(('^3%s^7'):format(text)) end
    return false, 'disabled'
  end
  function off() return say(theirs == '' and 'a resource uses the items, but Config.Modules.items is off (config.lua)' or theirs .. ' keeps the items: a resource asks ZEX for what only its own items can do') end
  -- Config.Resources.Inventory: another resource keeps the items. ZEX passes on to its exports, with the same names and
  -- the number of the player first: AddItem(id, name, count, data). README.md, "The resources around ZEX".
  local function pass(name, ...)
    if GetResourceState(theirs) ~= 'started' then return say(('%s (Config.Resources.Inventory) is not running: no item can be given or read'):format(theirs)) end
    local other, args = exports[theirs], table.pack(...)
    local r = table.pack(pcall(function() return other[name](other, table.unpack(args, 1, args.n)) end))
    if not r[1] then return say(('%s (Config.Resources.Inventory), %s: %s'):format(theirs, name, tostring(r[2]))) end
    return table.unpack(r, 2, r.n)
  end
  local M = ZEX.Players.Methods
  for _, name in ipairs({ 'RegisterItem', 'RegisterUsableItem', 'RegisterStash' }) do ZEX.Publish(name, off) end
  ZEX.Publish('GetStash', function() return nil end)
  ZEX.Publish('GetItems', function() return {} end)
  ZEX.Publish('GetDrops', function() return {} end)
  ZEX.Publish('GetItemSettings', function() return nil end)
  for _, name in ipairs({ 'addItem', 'removeItem', 'canCarryItem', 'setItemData', 'setMaxWeight', 'useItem', 'giveItem', 'dropItem', 'placeItem',
    'pickupItem', 'moveItem', 'openStash', 'closeStash', 'renameItem', 'openVehicle', 'openDrop', 'openPlayer' }) do M[name] = off end
  for _, name in ipairs({ 'getItemCount', 'getWeight', 'getMaxWeight' }) do M[name] = function() off() return 0 end end
  function M.getInventory() off() return {} end
  function M.getItem() off() return nil end
  for _, name in ipairs({ 'move', 'give', 'drop', 'pickup', 'use', 'close', 'rename', 'vehicle', 'open' }) do ZEX.RegisterServerCallback('zex:items:' .. name, off) end
  if theirs ~= '' then
    for _, name in ipairs({ 'RegisterItem', 'RegisterUsableItem', 'RegisterStash' }) do ZEX.Publish(name, function(...) return pass(name, ...) end) end
    ZEX.Publish('GetItems', function() return pass('GetItems') or {} end)
    local empty = { getItemCount = 0, getWeight = 0, getMaxWeight = 0, getInventory = {} }
    for _, name in ipairs({ 'addItem', 'removeItem', 'canCarryItem', 'getItemCount', 'getInventory', 'getItem', 'setItemData', 'getWeight', 'getMaxWeight', 'useItem', 'openStash' }) do
      local export = name:sub(1, 1):upper() .. name:sub(2)
      M[name] = function(s, ...)
        if not M.isOnline(s) then return empty[name] or false, 'left' end
        local r = table.pack(pass(export, s.src, ...))
        if empty[name] ~= nil and not r[1] then return ZEX.Copy(empty[name]) end
        return table.unpack(r, 1, r.n)
      end
    end
  end
  function I.Reload() return true end
  return
end

-- Returns true, or false and what is wrong.
ZEX.Publish('RegisterItem', function(name, d)
  local who = GetInvokingResource() or GetCurrentResourceName()
  local function no(why)
    print(('^1%s: the item "%s" is refused, %s^7'):format(who, tostring(name), why))
    return false, why
  end
  if type(name) ~= 'string' or ZEX.CleanName(name, 32) ~= name then return no('its name must only have small letters, digits and _') end
  d = d or {}
  if type(d) ~= 'table' then return no('it needs a list between { }') end
  for _, key in ipairs({ 'weight', 'max', 'stack' }) do
    if d[key] ~= nil and not whole(d[key]) then return no(key .. ' must be a whole number') end
  end
  if d.bag and (type(d.bag) ~= 'table' or not whole(d.bag.slots, 200) or not whole(d.bag.weight)) then return no('write bag = { slots = …, weight = … }, 200 slots at most') end
  requests[name] = {
    name = name, label = ZEX.CleanText(d.label or '', 64), weight = d.weight or 0, max = d.max or 0, stack = d.stack or 0,
    model = d.model and ZEX.CleanText(d.model, 64) or nil, bag = d.bag and { slots = d.bag.slots, weight = d.bag.weight } or nil,
  }
  count = count + 1
  if not I.list[name] then
    I.list[name] = ZEX.Copy(requests[name])
    I.list[name].label = labelOf(name, requests[name].label)
  end
  ZEX.Soon('items', I.Reload)
  return true
end)

-- { water = { name, label, weight, max, stack, model, bag } }
ZEX.Publish('GetItems', function() return ZEX.Copy(I.list) end)
