-- Too many vehicles: /dvall, and what Config.Vehicles asks for.
--   Banned       refused by /car; made another way, removed
--   PerPlayer    above it, the oldest empty one of this player goes, never with somebody close to it
--   CleanEvery   the empty ones go every so many minutes, announced one minute before
--   Keep         the two above never take these, nor count them. Above KeepMax in all, the oldest empty ones with nobody
--                close go all the same. /dv, /dvall and Banned take them as any other
-- By itself ZEX never removes a vehicle of zex_vehicles (it belongs to a character) nor one made by a script of the server.
local T, S = ZEX.Text, Config.Vehicles
local CLOSE, AT_ONCE = 40.0, 10   -- metres; vehicles removed before a short rest

local banned = {}
for _, name in pairs(S.Banned) do banned[name:lower()] = true end
-- A name to spawn, or a ready look of one: "lazer_x_preset1".
function ZEX.IsVehicleBanned(name)
  name = tostring(name):lower()
  if banned[name] then return true end
  for b in pairs(banned) do if name:sub(1, #b + 1) == b .. '_' and name:find('_preset%d*$') then return true end end
  return false
end

-- The models of Keep, each with its ready looks.
local kept = {}
for _, name in pairs(S.Keep) do
  name = name:lower()
  kept[GetHashKey(name) & 0xFFFFFFFF] = true
  for line in (ZEX.VehicleNames or ''):gmatch('[^\r\n]+') do
    local look = line:match('^(%S+_preset%d+) ')
    if look and look:sub(1, #name + 1) == name .. '_' then kept[GetHashKey(look) & 0xFFFFFFFF] = true end
  end
end
local function isKept(v) return next(kept) ~= nil and kept[(GetEntityModel(v) or 0) & 0xFFFFFFFF] == true end

-- How many people are inside; f(id) for each.
local function inside(v, f)
  local n = 0
  if ZexM.GetVehicleOccupants then   -- the server knows them: no need to look at every player for every seat
    for _, id in pairs(ZexM.GetVehicleOccupants(v) or {}) do
      n = n + 1
      if f then f(tonumber(id)) end
    end
    return n
  end
  for seat = -1, 15 do
    local ped = GetPedInVehicleSeat(v, seat)
    if ped and ped ~= 0 then
      n = n + 1
      if f then for _, id in ipairs(GetPlayers()) do if GetPlayerPed(id) == ped then f(tonumber(id)) break end end end
    end
  end
  return n
end
-- Their own game puts them beside the vehicle.
local function getOut(v, text)
  return inside(v, function(id)
    if text then ZEX.Notify(id, text, 'error') end
    TriggerClientEvent('zex:do', id, 'out')
  end)
end
local function delete(list, empty)
  local n = 0
  for i, v in ipairs(list) do
    if not empty or inside(v) == 0 then DeleteEntity(v) n = n + 1 end   -- somebody got in meanwhile: it stays
    if i % AT_ONCE == 0 then Wait(250) end
  end
  return n
end

-- The number of a vehicle: who made it (1: the server), then its turn. The smallest of a player is their oldest.
local function maker(v) return v >> 16 end

-- The keys of the vehicles that belong to characters, or nil: the database does not answer, so nothing is removed.
local function owned()
  local keys = {}
  if not ZEX.Module('vehicles') then return keys end
  local l = ZEX.Database.Read("SELECT vehicle_key FROM zex_vehicles WHERE vehicle_key <> ''")
  if not l then return nil end
  for _, row in ipairs(l) do keys[row.vehicle_key] = true end
  return keys
end
local function belongs(v, keys)
  if not next(keys) then return false end
  local info = ZexM.GetNetworkVehicle and ZexM.GetNetworkVehicle(v)
  return info and info.key and keys[info.key] or false
end

-- Where everybody is, and whether somebody is close to a vehicle.
local function everybody()
  local l = {}
  for _, id in ipairs(GetPlayers()) do l[#l + 1] = ZEX.GetPlayerCoords(tonumber(id)) end
  return l
end
local function isClose(v, people)
  local p = GetEntityCoords(v)
  for _, q in ipairs(people) do if #(vector3(p.x, p.y, p.z) - vector3(q.x, q.y, q.z)) < CLOSE then return true end end
  return false
end

-- /dvall, and /dv with a number ----------------------------------------------------------------------

-- Every game hides them at once and puts its player beside (cleaning_client.lua), then the server removes them, AT_ONCE by AT_ONCE.
local NEAR = 400.0   -- metres beyond the radius: further, a game is not told where the command was written
local turn, busy, told = 0, false, {}   -- told: turn → what the game of the one who asked has counted

local function gone(v)
  if ZexM.GetNetworkVehicle then return ZexM.GetNetworkVehicle(v) == nil end
  return not DoesEntityExist(v)
end
-- job: whom it was sent to, and what; read again if this stops on an error.
local function clear(src, what, radius, at, job)
  local list, out = {}, 0
  for _, v in ipairs(GetAllVehicles()) do
    local take = true
    if radius then
      local p = GetEntityCoords(v)
      take = #(vector3(p.x, p.y, p.z) - vector3(at.x, at.y, at.z)) <= radius and ZEX.SameInstanceAsVehicle(src, v)
    end
    if take then
      local n = inside(v)
      if what ~= 'empty' or n == 0 then list[#list + 1] = v out = out + n end
    end
  end
  turn = turn + 1
  local mine = turn
  local people = {}
  job.turn, job.list, job.people = mine, list, people
  for _, id in ipairs(GetPlayers()) do
    id = tonumber(id)
    if not radius or id == src or ZEX.SameInstance(src, id) then
      local q = radius and ZEX.GetPlayerCoords(id)
      local near = not radius or id == src or q and #(vector3(q.x, q.y, q.z) - vector3(at.x, at.y, at.z)) <= radius + NEAR
      people[#people + 1] = id
      TriggerClientEvent('zex:clear', id, { turn = mine, ids = list, empty = what == 'empty' or nil, yours = id == src or nil,
        radius = near and radius or nil, at = near and at and { x = at.x, y = at.y, z = at.z } or nil, far = not near or nil })
    end
  end
  Wait(out > 0 and 700 or 400)          -- everybody out, and a few images without them: only then are they removed
  local n, keep, failed = 0, {}, {}
  local function remove(l, again)
    for i, v in ipairs(l) do
      if what == 'empty' and inside(v) > 0 then keep[#keep + 1] = v   -- somebody got in meanwhile: it stays
      elseif gone(v) then n = n + 1
      else
        DeleteEntity(v)
        if gone(v) then n = n + 1 else
          local l = again and keep or failed
          l[#l + 1] = v
        end
      end
      if i % AT_ONCE == 0 and i < #l then Wait(250) end
    end
  end
  remove(list)
  if failed[1] then Wait(500) remove(failed, true) end
  for _, id in ipairs(people) do TriggerClientEvent('zex:clearDone', id, mine, keep) end
  return n, mine
end
RegisterNetEvent('zex:cleared', function(t, own, still)
  own, still = math.tointeger(tonumber(own)), math.tointeger(tonumber(still))
  if told[t] and told[t].by == source and own and still then told[t].own, told[t].still = math.max(0, math.min(own, 5000)), math.max(0, still) end
end, { debit = 5 })

function ZEX.ClearVehicles(src, what, radius)
  if radius and src == 0 then return ZEX.Answer(src, T('in_game_only'), 'error') end
  local at = radius and ZEX.GetPlayerCoords(src)
  if radius and not at then return ZEX.Answer(src, T('no_position'), 'error') end
  if busy then return ZEX.Answer(src, T('dvall_going'), 'error') end
  busy = true
  CreateThread(function()
    local r, job = { by = src }, {}
    told[turn + 1] = r
    local ok, n, mine = pcall(clear, src, what, radius, at, job)
    busy = false
    if not ok then
      told[turn] = nil
      print('^1/dvall: ' .. tostring(n) .. '^7')
      local keep = {}
      for _, v in ipairs(job.list or {}) do
        local known, left = pcall(gone, v)
        if not (known and left) then keep[#keep + 1] = v end
      end
      for _, id in ipairs(job.people or {}) do TriggerClientEvent('zex:clearDone', id, job.turn, keep) end   -- seen again everywhere
      return
    end
    local stop = GetGameTimer() + 20000   -- what their own game had, and what it could not remove
    while src ~= 0 and not r.own and DoesPlayerExist(src) and GetGameTimer() < stop do Wait(50) end
    told[mine] = nil
    if (r.still or 0) > 0 then print(('^3/dvall: %d vehicle(s) removed by the server are still in the game of player %s^7'):format(r.still, src)) end
    if src == 0 or DoesPlayerExist(src) then ZEX.Answer(src, T('dvall_done', math.max(0, n - (r.still or 0)) + (r.own or 0)), 'success') end
  end)
end

if ZEX.Module('commands') then
  ZEX.Command('dvall', function(src, args)
    local what = (args.zone or '50'):lower()
    local radius = tonumber(what)
    if not radius and what ~= 'all' and what ~= 'empty' or radius and not (radius > 0) then return false end
    return ZEX.ClearVehicles(src, what, radius)
  end, { { name = 'zone', optional = true, hint = 'dvall' } })
end

-- By itself ------------------------------------------------------------------------------------------

local function empties(keys)
  local l = {}
  for _, v in ipairs(GetAllVehicles()) do
    if maker(v) > 1 and not isKept(v) and inside(v) == 0 and not belongs(v, keys) then l[#l + 1] = v end
  end
  return l
end

if S.CleanEvery > 0 then
  local function round()
    local keys = owned()
    if not keys or #empties(keys) == 0 then return Wait(60000) end   -- nothing to remove: nothing is said
    ZEX.Notify(-1, T('clean_minute'), 'announce', 50, T('clean_title'))
    Wait(50000)
    ZEX.Notify(-1, T('clean_seconds'), 'announce', 10, T('clean_title'))
    Wait(10000)
    keys = owned()   -- one may have been bought meanwhile
    if keys then print(('%d empty vehicle(s) removed'):format(delete(empties(keys), true))) end
  end
  CreateThread(function()
    while true do
      Wait(math.max(0, math.floor((S.CleanEvery - 1) * 60000)))
      local ok, problem = pcall(round)
      if not ok then print('^1vehicles: ' .. tostring(problem) .. '^7') Wait(60000) end
    end
  end)
end

local told = {}   -- the banned ones already said, while they are there
local function removeBanned()
  local l, now = {}, {}
  for _, v in ipairs(GetAllVehicles()) do
    local model = (GetEntityModel(v) or 0) & 0xFFFFFFFF
    if S.models[model] then
      getOut(v, not told[v] and T('vehicle_banned') or nil)
      l[#l + 1], now[v] = v, true
      if not told[v] then print(('banned vehicle removed: %s, made by %s'):format(S.models[model], maker(v) == 1 and 'the server' or maker(v))) end
    end
  end
  told = now
  if l[1] then Wait(100) delete(l) end
end

local function removeExtra()
  local of, people, keys = {}, nil, nil
  for _, v in ipairs(GetAllVehicles()) do
    local who = maker(v)
    if who > 1 and not isKept(v) then of[who] = of[who] or {} table.insert(of[who], v) end
  end
  for _, l in pairs(of) do
    if #l > S.PerPlayer then
      people = people or everybody()
      local free = {}   -- those that can go: empty, nobody close
      for _, v in ipairs(l) do
        if inside(v) == 0 and not isClose(v, people) then free[#free + 1] = v end
      end
      if free[1] then   -- the database is only asked then
        keys = keys or owned()
        if not keys then return end
        local left = -S.PerPlayer
        for _, v in ipairs(l) do if not belongs(v, keys) then left = left + 1 end end
        table.sort(free)
        for _, v in ipairs(free) do
          if left <= 0 then break end
          if not belongs(v, keys) and inside(v) == 0 then DeleteEntity(v) left = left - 1 end
        end
      end
    end
  end
end

-- Too many of Keep: the oldest go first, by their order of arrival on the server.
local arrived, last = {}, 0
local function removeKept()
  local l, now = {}, {}
  for _, v in ipairs(GetAllVehicles()) do if maker(v) > 1 and isKept(v) then l[#l + 1] = v end end
  table.sort(l)
  for _, v in ipairs(l) do
    if not arrived[v] then last = last + 1 end
    now[v] = arrived[v] or last
  end
  arrived = now
  local left = #l - S.KeepMax
  if S.KeepMax == 0 or left <= 0 then return end
  local people, free = everybody(), {}
  for _, v in ipairs(l) do if inside(v) == 0 and not isClose(v, people) then free[#free + 1] = v end end
  local keys = free[1] and owned()
  if not keys then return end
  table.sort(free, function(a, b) return now[a] < now[b] end)
  for _, v in ipairs(free) do
    if left <= 0 then break end
    if not belongs(v, keys) and inside(v) == 0 then DeleteEntity(v) left = left - 1 end
  end
end

local keeps = next(kept) and (S.PerPlayer > 0 or S.CleanEvery > 0)
if next(banned) or S.PerPlayer > 0 or keeps then
  S.models = {}
  for name in pairs(banned) do S.models[GetHashKey(name) & 0xFFFFFFFF] = name end
  CreateThread(function()
    local turn = 0
    while true do
      Wait(250)
      turn = (turn + 1) % 40   -- the banned ones four times a second, the extra ones every two seconds, those of Keep every ten
      local ok, problem = pcall(function()
        if next(banned) then removeBanned() end
        if turn % 8 == 0 and S.PerPlayer > 0 then removeExtra() end
        if turn == 0 and keeps then removeKept() end
      end)
      if not ok then print('^1vehicles: ' .. tostring(problem) .. '^7') Wait(30000) end
    end
  end)
end
