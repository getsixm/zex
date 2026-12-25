-- The items, seen by the player. ZEX draws nothing: another resource shows the window with these
-- functions and events. Each request is checked and done by the server.
--
--   ZEX.GetInventory()            { label, slots, weight, maxWeight, items = { { slot, name, label, count, data, weight, model } } }
--   ZEX.GetInventory('open')      the open stash; ZEX.GetInventory(item.data.bag): a bag they carry
--   ZEX.UseItem(slot), GiveItem(slot, player, count), DropItem(slot, count), PickupItem(id, slot),
--   MoveItem(from, slot, to, toSlot, count), CloseStash(),
--   RenameItem(slot, name), OpenVehicle(network id, 'trunk' or 'glovebox'),
--   OpenDrop(id): a bag on the ground. They return true, or false and why.
--   In a thread.
--
--   zex:onInventory (which, content)         a whole inventory arrives; content nil: it is closed
--   zex:onSlots     (which, slots, weight)   these slots changed; count = 0: empty slot
--   zex:onDrops     (items)                  the items on the ground around the player changed
local open = {}   -- 'player', 'open' or the number of a bag → content; items by number of slot
local ground = {}

local function view(inv)
  if not inv then return nil end
  local c = { label = inv.label, slots = inv.slots, weight = inv.weight, maxWeight = inv.maxWeight, items = {} }
  for _, o in pairs(inv.items) do c.items[#c.items + 1] = ZEX.Copy(o) end
  table.sort(c.items, function(a, b) return a.slot < b.slot end)
  return c
end

RegisterNetEvent('zex:inventory', function(which, content)
  if content then
    local slots = {}
    for _, o in ipairs(content.items) do slots[o.slot] = o end
    content.items = slots
  end
  open[which] = content or nil
  TriggerEvent('zex:onInventory', which, view(open[which]))
end)

RegisterNetEvent('zex:slots', function(which, slots, weight)
  local inv = open[which]
  if not inv then return end
  for _, o in ipairs(slots) do inv.items[o.slot] = o.count > 0 and o or nil end
  inv.weight = weight
  TriggerEvent('zex:onSlots', which, ZEX.Copy(slots), weight)
end)

local function onGround()
  local l = {}
  for _, d in pairs(ground) do l[#l + 1] = ZEX.Copy(d) end
  return l
end
-- Only the items around the player, and only what changes. fresh: forget what was known.
RegisterNetEvent('zex:drops', function(new, gone, fresh)
  if fresh then ground = {} end
  for _, id in ipairs(gone) do ground[id] = nil end
  for _, d in ipairs(new) do ground[d.id] = d end
  TriggerEvent('zex:onDrops', onGround())
end)

-- Another inventory keeps the items (Config.Resources.Inventory): theirs is asked to the server, every 2 seconds at most and
-- only while a script reads it. The first answer comes a moment later: nil until then.
-- An answer older than 15 seconds, or of another character, is never given. No answer: asked again 30 seconds later.
local theirs = { next = 0, got = 0 }
AddEventHandler('zex:onPlayerLoaded', function() theirs = { next = 0, got = 0 } end)
local function askTheirs()
  local now, mine = GetGameTimer(), theirs
  if now - mine.got > 15000 then mine.content = nil end
  if now < mine.next or not ZEX.IsPlayerLoaded() then return end
  mine.next = now + 30000
  CreateThread(function()
    local content = ZEX.AwaitServerCallback('zex:items:theirs')
    if not content then return end
    mine.content, mine.got = content, GetGameTimer()
    mine.next = mine.got + 2000
  end)
end
ZEX.Publish('GetInventory', function(which)
  which = which or 'player'
  if which ~= 'player' or open.player then return view(open[which]) end
  askTheirs()
  return theirs.content and ZEX.Copy(theirs.content) or nil
end)
ZEX.Publish('GetDrops', onGround)
for name, call in pairs({ UseItem = 'use', GiveItem = 'give', DropItem = 'drop', PickupItem = 'pickup', MoveItem = 'move', CloseStash = 'close',
  RenameItem = 'rename', OpenVehicle = 'vehicle', OpenDrop = 'open' }) do
  ZEX.Publish(name, function(...) return ZEX.AwaitServerCallback('zex:items:' .. call, ...) end)
end
