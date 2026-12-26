-- The names on the map, in the game of this player. The server chooses them (server/mapname.lua); without one, ZexM writes
-- the name of the account. ZexM puts the name back by itself after a death or another model.
local ready = GetMainPlayerBlipId ~= nil and SixM.SetPlayerBlipName ~= nil   -- an older ZexM has neither

local function name(id, text)
  if not ready then return end
  if id ~= GetPlayerServerId(PlayerId()) then return SixM.SetPlayerBlipName(id, text or nil) end
  BeginTextCommandSetBlipName('STRING')
  AddTextComponentSubstringPlayerName(text or '')   -- empty: the name of the account
  EndTextCommandSetBlipName(GetMainPlayerBlipId())
end

RegisterNetEvent('zex:settings', function(s)
  for _, p in ipairs(s.mapnames or {}) do name(p.id, p.text) end
end)
RegisterNetEvent('zex:mapname', name)

-- The name of the account of another player, to show it: their number if it is a link. id: their number on the server.
local links = {}
RegisterNetEvent('zex:linkName', function(id, on) links[id] = on or nil end)
RegisterNetEvent('zex:settings', function(s)
  links = {}
  for _, id in ipairs(s.linkNames or {}) do links[id] = true end
end)
ZEX.Publish('ShownName', function(id, account) return links[id] and ('[%d]'):format(id) or account end)
