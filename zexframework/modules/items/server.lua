-- What the player asks from their game: moving, and the list of what they may ask. players.lua, ground.lua, stashes.lua and
-- vehicles.lua do it.
if not ZEX.Module('items') then return end
local Players, I, S = ZEX.Players, ZEX.Inventories, ZEX.Saving
local M = Players.Methods

-- For the resource that shows the items: { distance, trunk, glovebox }.
ZEX.Publish('GetItemSettings', function()
  return { distance = Config.ItemDistance, trunk = Config.VehicleTrunk.slots > 0, glovebox = Config.VehicleGlovebox.slots > 0 }
end)

-- Moving --------------------------------------------------------------------------------------------
--
-- From where and to where: 'player', 'open' (the open stash), or the number of a bag they carry.
local function find(s, which)
  if which == 'player' then return I.Of(s) end
  if which == 'open' then
    local o = I.Open[s.src]
    if not o then return nil, 'stash' end
    if o.at and not I.Near(s.src, o.at) or o.still and not o.still() then M.closeStash(s) return nil, 'far' end
    o.inv.seen = os.time()
    return o.inv
  end
  local bag = type(which) == 'string' and I.all['bag:' .. which]
  if bag and (bag.parent == I.Of(s) or I.Open[s.src] and bag.parent == find(s, 'open')) then return bag end
  return nil, 'bag'
end

-- player.moveItem('player', 3, 'open', nil, 2): 2 items of slot 3 to the open stash.
M.moveItem = I.Here(function(s, from, slot, to, toSlot, n)
  local a, no = find(s, from)
  if not a then return false, no end
  local b, no2 = find(s, to)
  if not b then return false, no2 end
  local ok, why = I.Move(a, slot or 0, b, toSlot, n)
  if ok and a ~= b then
    TriggerEvent('zex:itemMoved', s.src, a.key, b.key)
    local o = I.Open[s.src]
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
    if name == 'rename' and ZEX.RefusesLink(src, (select(2, ...))) then return true end   -- already told
    return M[method](s, ...)
  end)
end

-- Cleaning ------------------------------------------------------------------------------------------

-- Leaving, or changing character: what was open closes.
local function closeOpen(src)
  local o = I.Open[src]
  I.Open[src], I.Carried[src] = nil, nil
  if o and o.closed then o.closed() end
end
AddEventHandler('zex:characterLeaving', closeOpen)
AddEventHandler('zex:playerDropped', function(src)
  closeOpen(src)
  dropped[src] = nil
  -- Their bags are written with their record, and leave the memory with it.
  local s = Players.Session(src)
  for _, u in ipairs(s and I.Unwritten(I.Of(s)) or {}) do S.Link(s.record, u) S.Plan(s.record, 0) end
end)
