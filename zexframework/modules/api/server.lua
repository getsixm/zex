-- A player by their number, for a script written without ZEX: only exports, no import.lua, nothing to start before.
--
--   exports.zexframework:GetMoney(source)                 500
--   exports.zexframework:AddItem(source, 'water', 2)      true, or false and why
--
-- Each one calls the function of the player with the same name: same checks, same answers, same events. A player who is
-- not there (yet): 0, false or an empty list, then 'left'.
local EMPTY = {}
local ANSWERS = {   -- the export → the function of the player, and the answer without a player
  { 'GetMoney', 'getMoney', 0 }, { 'AddMoney', 'addMoney', false }, { 'RemoveMoney', 'removeMoney', false }, { 'SetMoney', 'setMoney', false },
  { 'GetAccountMoney', 'getAccountMoney', 0 }, { 'GetAccounts', 'getAccounts', EMPTY },
  { 'AddAccountMoney', 'addAccountMoney', false }, { 'RemoveAccountMoney', 'removeAccountMoney', false }, { 'SetAccountMoney', 'setAccountMoney', false },
  { 'GetInventory', 'getInventory', EMPTY }, { 'GetItem', 'getItem', nil }, { 'GetItemCount', 'getItemCount', 0 },
  { 'AddItem', 'addItem', false }, { 'RemoveItem', 'removeItem', false }, { 'CanCarryItem', 'canCarryItem', false }, { 'SetItemData', 'setItemData', false },
  { 'GetWeight', 'getWeight', 0 }, { 'GetMaxWeight', 'getMaxWeight', 0 },
  { 'GetJob', 'getJob', nil }, { 'HasJob', 'hasJob', false }, { 'SetJob', 'setJob', false },
  { 'GetGroup', 'getGroup', nil }, { 'HasGroup', 'hasGroup', false },
  { 'GetIdentity', 'getIdentity', nil }, { 'GetMeta', 'getMeta', nil }, { 'SetMeta', 'setMeta', false },
}

for _, a in ipairs(ANSWERS) do
  local method, none = a[2], a[3]
  ZEX.Publish(a[1], function(id, ...)
    local player = ZEX.GetPlayer(tonumber(id or ''))
    if player then return player[method](...) end
    if none == EMPTY then return {} end   -- never the same table twice
    return none, 'left'
  end)
end

ZEX.Publish('HasItem', function(id, name, count) return ZEX.GetItemCount(id, name) >= (tonumber(count) or 1) end)

-- Everything to read, in one normal table (pairs and json.encode work on it). nil: not there (yet).
ZEX.Publish('GetPlayerData', function(id)
  local p = ZEX.GetPlayer(tonumber(id or ''))
  if not p then return nil, 'left' end
  return {
    source = p.source, identifier = p.identifier, name = p.name, characterId = p.characterId,
    group = p.group, job = ZEX.Copy(p.job), identity = p.getIdentity(),
    money = p.getMoney(), accounts = p.getAccounts(), inventory = p.getInventory(),
  }
end)
