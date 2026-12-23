-- Handcuffs. Kept by account while the server runs: leaving and coming back does not free a player, "restart zexframework" neither.
-- The handcuffs of zex_inventory, a police menu or a script use the same functions.
--
--   ZEX.IsCuffed(id)          true or false
--   ZEX.SetCuffed(id, on)     true, or false and 'left'
--   player.isCuffed()  player.setCuffed(on)
--   zex:cuffChanged (id, on) on the server, zex:onCuffed (on) on the client
local Players = ZEX.Players
local M = Players.Methods
local cuffed = {}   -- identifier → true
-- Written with the character, with the number of this run of the server: after a restart of the server, they are free.
table.insert(Players.OnLoad, function(r)
  if r.meta.zex_cuffed == ZEX.Run then cuffed[r.identifier] = true else r.meta.zex_cuffed = nil end
end)

function M.isCuffed(s) return cuffed[s.identifier] == true end
function M.setCuffed(s, on)
  if not M.isOnline(s) then return false, 'left' end
  on = on == true
  if M.isCuffed(s) == on then return true end
  cuffed[s.identifier] = on or nil
  s.record.meta.zex_cuffed = on and ZEX.Run or nil
  ZEX.Saving.Change(s.record)
  TriggerClientEvent('zex:cuffed', s.src, on)
  TriggerEvent('zex:cuffChanged', s.src, on)
  return true
end

ZEX.Publish('IsCuffed', function(id)
  local s = Players.Session(id)
  return s ~= nil and M.isCuffed(s)
end)
ZEX.Publish('SetCuffed', function(id, on)
  local s = Players.Session(id)
  if not s or not s.record then return false, 'left' end
  return M.setCuffed(s, on)
end)

-- Back on the server: still cuffed. A revive or a death does not change it.
table.insert(Players.OnClient, function(s) TriggerClientEvent('zex:cuffed', s.src, M.isCuffed(s)) end)
