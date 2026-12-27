-- What the server asks the game of this player, once the right is checked.
local T = ZEX.Text
local known = {}

local function suggest()
  for _, c in ipairs(known) do
    if c.allowed then TriggerEvent('chat:addSuggestion', c.name, c.help, c.parameters)
    else TriggerEvent('chat:removeSuggestion', c.name) end
  end
end

RegisterNetEvent('zex:commands', function(list)
  known = list
  suggest()
end)

-- The chat forgets the commands when it restarts.
AddEventHandler('onClientResourceStart', function(resource)
  if resource ~= 'chat' then return end
  Wait(1000)
  suggest()
end)

local actions = {}
local invincible = false

local function myVehicle()
  local v = GetVehiclePedIsIn(PlayerPedId(), false)
  return v and v ~= 0 and v or nil
end

function actions.heal()
  local ped = PlayerPedId()
  local max = GetEntityMaxHealth(ped)
  SetEntityHealth(ped, max > 0 and max or 200)
end

-- on: what the server wants. Nothing from an older one: the other way round.
function actions.god(on)
  if on == nil then on = not invincible end
  if on == invincible then return end
  invincible = on
  local ped = PlayerPedId()
  SetEntityInvincible(ped, invincible)
  ZEX.Notify(T(invincible and 'god_on' or 'god_off'))
  -- At each image, only while /god is on: put on the new character after a death or another model, and put back when another
  -- script turned it off. Never on someone who is dying: KillPlayer takes it off for that, and their health reads 1 until the
  -- game counts them dead. After two seconds, 1 is only a low health.
  local since
  while invincible do
    Wait(0)
    local now = PlayerPedId()
    local off = GetPlayerInvincible and not GetPlayerInvincible(PlayerId())
    since = off and (since or GetGameTimer()) or nil
    local health = off and GetEntityHealth(now) or 0
    if invincible and (now ~= ped or health > 1 or health > 0 and GetGameTimer() - since > 2000) then
      ped = now
      SetEntityInvincible(ped, true)
    end
  end
end

-- f(ped) now, then again each time the character changes (a death, another model), while `on()` says so.
local function keep(on, f)
  local ped
  while on() do
    if PlayerPedId() ~= ped then ped = PlayerPedId(); f(ped) end
    Wait(1000)
  end
end

local frozen, flying = false, false
local function hold(yes)
  FreezeEntityPosition(PlayerPedId(), yes)
  local v = myVehicle()
  if v then FreezeEntityPosition(v, yes) end
end

function actions.freeze(on)
  if frozen == on then return end
  frozen = on
  if not on then return hold(false) end
  keep(function() return frozen end, function() hold(true) end)
end

-- With /god on, the game heals them at each image: it is taken off first, as KillPlayer does, and /god puts it back once they are up.
function actions.kill()
  if invincible then SetEntityInvincible(PlayerPedId(), false) end
  SetEntityHealth(PlayerPedId(), 0)
end

local function ghost(who, yes)
  SetEntityVisible(who, not yes, false)
  SetEntityCollision(who, not yes, not yes)
  if yes or not frozen then FreezeEntityPosition(who, yes) end
end
local watched, watchedAt   -- /watch: the player this game stays on, and where the server sees them
local flyAt                -- /noclip: where they are

-- ZEX stops: nobody stays without a body.
AddEventHandler('onResourceStop', function(name)
  if name ~= GetCurrentResourceName() or not flying and not watched then return end
  ghost(myVehicle() or PlayerPedId(), false)
  if watched then SetEntityInvincible(PlayerPedId(), invincible) end
end)

-- It goes where the camera looks. Read at each image, only while it is on.
function actions.noclip(on)
  if flying == on then return end
  flying = on
  ZEX.Notify(T(on and 'noclip_on' or 'noclip_off'), 'info', on and 8 or nil)
  local function pressed(control) return IsControlPressed(0, control) and 1 or 0 end
  local who, last = nil, GetGameTimer()
  while flying do
    local now = myVehicle() or PlayerPedId()
    if now ~= who then
      if who and DoesEntityExist(who) then ghost(who, false) end
      who, flyAt = now, GetEntityCoords(now)
      ghost(who, true)
    end
    local t = GetGameTimer()
    local step = (t - last) / 1000 * (pressed(21) == 1 and 60.0 or 12.0)
    last = t
    local ahead, side, up = pressed(32) - pressed(33), pressed(35) - pressed(34), pressed(22) - pressed(36)
    if (ahead ~= 0 or side ~= 0 or up ~= 0) and not IsNuiFocused() and not watched then
      local r = GetFinalRenderedCamRot(2)
      local pitch, yaw = math.rad(r.x), math.rad(r.z)
      flyAt = vector3(flyAt.x + (math.cos(yaw) * side - math.sin(yaw) * math.cos(pitch) * ahead) * step,
        flyAt.y + (math.sin(yaw) * side + math.cos(yaw) * math.cos(pitch) * ahead) * step,
        flyAt.z + (math.sin(pitch) * ahead + up) * step)
      SetEntityCoordsNoOffset(who, flyAt.x, flyAt.y, flyAt.z, false, false, false)
    end
    Wait(0)
  end
  if who and not watched then ghost(who, false) end
end

-- /watch: on the player, unseen, held and without collision; the camera turns as usual. The server gives the place twice a second
-- and takes the character back at the end.
function actions.watch(id, place)
  local first = not watched
  watched, watchedAt = id, place
  if not id or not first then return end
  local ped = PlayerPedId()
  if IsPedInAnyVehicle(ped, false) then   -- the car stays where it is
    local p = GetEntityCoords(ped)
    SetEntityCoords(ped, p.x + 2.5, p.y, p.z + 0.5, false, false, false, false)
    Wait(100)
  end
  local held, seen   -- seen: where they were last, before they go back
  while watched do
    ped = PlayerPedId()
    if ped ~= held then held = ped; ghost(ped, true); SetEntityInvincible(ped, true) end   -- again when the character changes
    local player = GetPlayerFromServerId(watched)
    local other = player >= 0 and GetPlayerPed(player) or 0
    local p = watchedAt
    if other ~= 0 and other ~= ped and DoesEntityExist(other) then
      local there = GetEntityCoords(other)
      if #(there - vector3(p.x, p.y, p.z)) < 60.0 then p = there end   -- farther: they have just been moved
    end
    seen = p
    SetEntityCoordsNoOffset(ped, p.x, p.y, p.z + 0.3, false, false, false)
    Wait(0)
  end
  flyAt = vector3(watchedAt.x, watchedAt.y, watchedAt.z)
  if held and DoesEntityExist(held) then
    SetEntityCoordsNoOffset(held, watchedAt.x, watchedAt.y, watchedAt.z, false, false, false)   -- back, whatever came first: this or the move of the server
    local far = not flying and not frozen and seen and ZEX.HoldForGround(seen, watchedAt)
    ghost(held, flying or far); SetEntityInvincible(held, invincible)
    if far then
      SetEntityVisible(held, true, false); SetEntityCollision(held, true, true)
      ZEX.WaitForGround()
    end
  end
end

-- The ground at this point, searched from top to bottom.
local function groundAt(x, y)
  for _, h in ipairs({ 1000.0, 600.0, 300.0, 150.0, 75.0, 25.0 }) do
    local found, z = GetGroundZFor_3dCoord(x, y, h, false)
    if found then return z end
  end
end

function actions.tpm()
  local waypoint = GetFirstBlipInfoId(8)
  local to = DoesBlipExist(waypoint) and GetBlipInfoIdCoord(waypoint)
  if not to or (math.abs(to.x) < 1.0 and math.abs(to.y) < 1.0) then return ZEX.Notify(T('no_waypoint'), 'error') end
  local who = myVehicle() or PlayerPedId()
  local before = GetEntityCoords(who)
  local z = groundAt(to.x, to.y)
  local loaded = z ~= nil
  if not z then
    -- Ground not loaded yet: go there, still, and wait for the game to load the ground around (15 s at most).
    FreezeEntityPosition(who, true)
    SetEntityCoords(who, to.x, to.y, to.z > 1.0 and to.z or before.z, false, false, false, false)
    local stop = GetGameTimer() + 15000
    repeat Wait(100); loaded = HasCollisionLoadedAroundEntity(who) == true until loaded or GetGameTimer() > stop
    z = groundAt(to.x, to.y)
  end
  print(('tpm: ground %s, collision loaded %s'):format(z and ('%.1f'):format(z) or 'not found', tostring(loaded)))
  if z then
    SetEntityCoords(who, to.x, to.y, z + 1.0, false, false, false, false)
  else
    -- Last resort: a little above, let go: the game puts the character down by itself.
    SetEntityCoords(who, to.x, to.y, before.z + 2.0, false, false, false, false)
  end
  FreezeEntityPosition(who, false)
end

-- The closest names among the vehicles that ZexM can create, after those the server found by the name shown in
-- the game. None: no name looks like it.
local function closeNames(name, first)
  name = name:lower()
  local found = {}
  for _, v in ipairs(ZexM and ZexM.Vehicles and ZexM.Vehicles() or {}) do
    -- The beginning of a name is enough: "vola" finds "volatus".
    local d = #name >= 3 and v:find(name, 1, true) == 1 and 0 or ZEX.LettersApart(name, v)
    if d <= math.max(1, #name // 3) and IsModelInCdimage(GetHashKey(v)) ~= false then found[#found + 1] = { name = v, d = d } end
  end
  table.sort(found, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.name < b.name end)
  local names = {}
  for _, v in ipairs(first or {}) do
    if v:find('_preset%d*$') or IsModelInCdimage(GetHashKey(v)) ~= false then names[#names + 1] = v end
  end
  local most = math.max(3, #names)
  for _, f in ipairs(found) do
    local new = #names < most
    for _, n in ipairs(names) do new = new and n ~= f.name end
    if new then names[#names + 1] = f.name end
  end
  return names
end

local MODEL_WAIT, MODEL_TELL = 25000, 2000   -- ms: a slow PC reads a vehicle for a long time; told after 2 s
local loading = false   -- one /car at a time

-- The model, in memory. false: not in time.
local function readModel(model)
  RequestModel(model)
  local from, told = GetGameTimer(), false
  while not HasModelLoaded(model) do
    local spent = GetGameTimer() - from
    if spent > MODEL_WAIT then SetModelAsNoLongerNeeded(model) return false end
    if not told and spent > MODEL_TELL then told = true ZEX.Notify(T('vehicle_loading'), 'info', 6) end
    Wait(50)
  end
  return true
end

-- A vehicle, or a ready look of one ("cheetah2_excon_artpuzzle_preset1"): ZexM finds its vehicle itself.
function actions.car(name, first)
  name = tostring(name)
  local look = name:find('_preset%d*$') ~= nil
  local model = look and name or GetHashKey(name)
  if not look and (IsModelInCdimage(model) == false or IsModelAVehicle(model) == false) then
    local names = closeNames(name, first)
    if #names == 0 then return ZEX.Notify(T('unknown_vehicle', name), 'error') end
    return ZEX.Notify(T('unknown_vehicle_close', name, table.concat(names, ', ')), 'error', 8)
  end
  if look then RequestModel(model)
  else
    if loading then return ZEX.Notify(T('vehicle_loading'), 'info', 6) end
    loading = true
    local ok, there = pcall(readModel, model)
    loading = false   -- a refusal or a failure never blocks the next one
    if not ok then print('/car: ' .. tostring(there)) end
    if not ok or not there then return ZEX.Notify(T('vehicle_failed'), 'error') end
  end
  local ped = PlayerPedId()
  local p, h = GetEntityCoords(ped), GetEntityHeading(ped)
  -- On foot: right where the player stands. In a vehicle: 6 m in front, the old one stays.
  local ahead = IsPedInAnyVehicle(ped, false) and 6.0 or 0.0
  local x, y = p.x - math.sin(math.rad(h)) * ahead, p.y + math.cos(math.rad(h)) * ahead
  local found, z = GetGroundZFor_3dCoord(x, y, p.z + 3.0, false)
  if not found or math.abs(z - p.z) > 20.0 then z = p.z - 1.0 end
  local v, why = CreateVehicle(model, x, y, z, h, true, false)
  SetModelAsNoLongerNeeded(model)
  if not v or v == 0 then   -- the reason of ZexM, or where it wrote it
    return ZEX.Notify(T('vehicle_failed') .. ' ' .. (type(why) == 'string' and why or T('vehicle_console')), 'error', 8)
  end
  SetVehicleOnGroundProperly(v)
  SetPedIntoVehicle(ped, v, -1)
end

-- From here to its body, not to its middle: a bus or a plane is long.
local function distance(v, here)
  local p = GetEntityCoords(v)
  local far = #(p - here)
  local low, high = GetModelDimensions(GetEntityModel(v))
  if not low or not high or far > 60.0 then return far end
  local h, dx, dy = math.rad(GetEntityHeading(v)), here.x - p.x, here.y - p.y
  local x, y, z = dx * math.cos(h) + dy * math.sin(h), dy * math.cos(h) - dx * math.sin(h), here.z - p.z
  local function beyond(n, a, b) return math.max(a - n, 0.0, n - b) end
  return #(vector3(beyond(x, low.x, high.x), beyond(y, low.y, high.y), beyond(z, low.z, high.z)))
end
function actions.dv()
  local ped = PlayerPedId()
  local here, chosen = GetEntityCoords(ped), myVehicle()
  if chosen then
    -- the one they are in; ZEX.RemoveNow puts them beside it
  else
    local closest = 6.0
    for _, v in ipairs(GetGamePool('CVehicle') or {}) do
      local d = distance(v, here)
      if d < closest and not ZEX.IsLeaving(v) then chosen, closest = v, d end
    end
  end
  if not chosen then return ZEX.Notify(T('no_vehicle'), 'error') end
  local id = ZexM.GetVehicleNetworkId and ZexM.GetVehicleNetworkId(chosen) or 0
  ZEX.RemoveNow(chosen, function(v) if id == 0 then DeleteVehicle(v) else TriggerServerEvent('zex:dv', id) end end, id ~= 0)   -- 0: only in this game
end
function actions.out() ZEX.LeaveVehicleNow() end

function actions.dvHere(id)
  local v = ZexM.GetVehicleFromNetworkId(id)
  if v and v ~= 0 then ZEX.VehicleAnswer(v, true) DeleteVehicle(v) end
end

-- The server has refused: it does not know this vehicle, or it is too far from them.
function actions.dvKept(id)
  local v = ZexM.GetVehicleFromNetworkId(id)
  if v and v ~= 0 then ZEX.VehicleAnswer(v, false) end
end
function actions.dvDone(id)
  local v = ZexM.GetVehicleFromNetworkId(id)
  if v and v ~= 0 then ZEX.VehicleAnswer(v, true) end
end

function actions.fix()
  local v = myVehicle()
  if v then SetVehicleFixed(v) else ZEX.Notify(T('no_vehicle'), 'error') end
end

RegisterNetEvent('zex:do', function(name, ...)
  if actions[name] then actions[name](...) end
end)

AddEventHandler('onClientResourceStop', function(resource)
  if resource ~= GetCurrentResourceName() then return end
  for _, c in ipairs(known) do TriggerEvent('chat:removeSuggestion', c.name) end
  if invincible then SetEntityInvincible(PlayerPedId(), false) end
  if frozen then frozen = false; hold(false) end
  if flying or watched then flying, watched = false, nil; ghost(myVehicle() or PlayerPedId(), false); SetEntityInvincible(PlayerPedId(), false) end
end)
