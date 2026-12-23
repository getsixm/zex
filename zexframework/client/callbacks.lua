-- Questions from the server to this game: server/callbacks.lua.
--   ZEX.RegisterClientCallback('garage:heading', function(...) return GetEntityHeading(PlayerPedId()) end)
-- Never a secret nor a decision here: a modified game answers what it wants.
local callbacks = {}   -- name → { f, resource }

-- Returns true, or false and 'taken', like on the server.
ZEX.Publish('RegisterClientCallback', function(name, f)
  local who, c = GetInvokingResource() or GetCurrentResourceName(), callbacks[name]
  if c and c.resource ~= who then
    print(('^1the client callback "%s" is already taken by "%s": "%s" does not get it. Change its name in one of them.^7'):format(tostring(name), c.resource, who))
    return false, 'taken'
  end
  callbacks[name] = { f = f, resource = who }
  return true
end)

RegisterNetEvent('zex:ask', function(id, name, ...)
  local c = callbacks[name]
  if not c then return TriggerServerEvent('zex:reply', id, false, 'missing') end
  local r = table.pack(pcall(c.f, ...))
  if not r[1] then
    print(('^1callback "%s" (%s): %s^7'):format(name, c.resource, tostring(r[2])))
    return TriggerServerEvent('zex:reply', id, false, 'error')
  end
  TriggerServerEvent('zex:reply', id, true, table.unpack(r, 2, r.n))
end)

AddEventHandler('onClientResourceStop', function(resource)
  for name, c in pairs(callbacks) do if c.resource == resource then callbacks[name] = nil end end
end)
