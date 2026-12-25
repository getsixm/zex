-- Questions from the game of a player to the server.
--   server: ZEX.RegisterServerCallback('garage:list', function(source, ...) return cars end)
--   client: local cars = ZEX.AwaitServerCallback('garage:list', ...)
local callbacks = {}   -- name → { f, resource }

-- Returns true, or false and 'taken': a name belongs to the resource that took it first, until it stops.
ZEX.Publish('RegisterServerCallback', function(name, f)
  local who, c = GetInvokingResource() or GetCurrentResourceName(), callbacks[name]
  if c and c.resource ~= who then
    print(('^1the server callback "%s" is already taken by "%s": "%s" does not get it. Change its name in one of them.^7'):format(tostring(name), c.resource, who))
    return false, 'taken'
  end
  callbacks[name] = { f = f, resource = who }
  return true
end)

-- "debit" is ZexM's own word: the most calls per second and per player.
RegisterNetEvent('zex:call', function(id, name, ...)
  local src = source
  if math.type(id) ~= 'integer' or type(name) ~= 'string' then return end
  local c = callbacks[name]
  if not c then return TriggerClientEvent('zex:answer', src, id, false) end
  local r = table.pack(pcall(c.f, src, ...))
  if not r[1] then
    print(('^1callback "%s" (%s): %s^7'):format(name, c.resource, tostring(r[2])))
    return TriggerClientEvent('zex:answer', src, id, false)
  end
  TriggerClientEvent('zex:answer', src, id, true, table.unpack(r, 2, r.n))
end, { debit = 20 })

AddEventHandler('onResourceStop', function(resource)
  for name, c in pairs(callbacks) do
    if c.resource == resource then callbacks[name] = nil end
  end
end)

-- Questions from the server to the game of a player -------------------------------------------------
--
--   local ok, heading = ZEX.AwaitClientCallback(source, 'garage:heading', ...)
-- In a thread. ok = false, then why: 'left', 'timeout' (no answer in 10 s), 'missing' (no script of the client answers
-- this name), 'error'. A player can answer anything: check it, like what an event brings.
local waiting, last = {}, 0   -- number → { src, promise }

ZEX.Publish('AwaitClientCallback', function(src, name, ...)
  src = math.tointeger(tonumber(src))
  if not src or not DoesPlayerExist(src) then return false, 'left' end
  last = last + 1
  local id, p = last, promise.new()
  waiting[id] = { src = src, promise = p }
  SetTimeout(10000, function()
    if waiting[id] then waiting[id] = nil; p:resolve({ false, 'timeout', n = 2 }) end
  end)
  TriggerClientEvent('zex:ask', src, id, name, ...)
  local r = Citizen.Await(p)
  return table.unpack(r, 1, r.n)
end)

RegisterNetEvent('zex:reply', function(id, ok, ...)
  local w = waiting[id]
  if not w or w.src ~= source then return end
  waiting[id] = nil
  w.promise:resolve(table.pack(ok == true, ...))
end, { debit = 20 })

AddEventHandler('playerDropped', function()
  local src = tonumber(source)
  for id, w in pairs(waiting) do
    if w.src == src then waiting[id] = nil; w.promise:resolve({ false, 'left', n = 2 }) end
  end
end)
