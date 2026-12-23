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

function actions.god()
  invincible = not invincible
  local ped = PlayerPedId()
  SetEntityInvincible(ped, invincible)
  ZEX.Notify(T(invincible and 'god_on' or 'god_off'))
  -- The character changes after a death or with the model: the setting is put on the new one.
  while invincible do
    Wait(1000)
    if invincible and PlayerPedId() ~= ped then ped = PlayerPedId(); SetEntityInvincible(ped, true) end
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

function actions.kill() SetEntityHealth(PlayerPedId(), 0) end

local function ghost(who, yes)
  SetEntityVisible(who, not yes, false)
  SetEntityCollision(who, not yes, not yes)
  if yes or not frozen then FreezeEntityPosition(who, yes) end
end

-- It goes where the camera looks. Read at each image, only while it is on.
function actions.noclip(on)
  if flying == on then return end
  flying = on
  ZEX.Notify(T(on and 'noclip_on' or 'noclip_off'), 'info', on and 8 or nil)
  local function pressed(control) return IsControlPressed(0, control) and 1 or 0 end
  local who, p, last = nil, nil, GetGameTimer()
  while flying do
    local now = myVehicle() or PlayerPedId()
    if now ~= who then
      if who and DoesEntityExist(who) then ghost(who, false) end
      who, p = now, GetEntityCoords(now)
      ghost(who, true)
    end
    local t = GetGameTimer()
    local step = (t - last) / 1000 * (pressed(21) == 1 and 60.0 or 12.0)
    last = t
    local ahead, side, up = pressed(32) - pressed(33), pressed(35) - pressed(34), pressed(22) - pressed(36)
    if (ahead ~= 0 or side ~= 0 or up ~= 0) and not IsNuiFocused() then
      local r = GetFinalRenderedCamRot(2)
      local pitch, yaw = math.rad(r.x), math.rad(r.z)
      p = vector3(p.x + (math.cos(yaw) * side - math.sin(yaw) * math.cos(pitch) * ahead) * step,
        p.y + (math.sin(yaw) * side + math.cos(yaw) * math.cos(pitch) * ahead) * step,
        p.z + (math.sin(pitch) * ahead + up) * step)
      SetEntityCoordsNoOffset(who, p.x, p.y, p.z, false, false, false)
    end
    Wait(0)
  end
  if who then ghost(who, false) end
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

-- How many letters to change, add or remove to go from one name to the other.
local function distance(a, b)
  local row = {}
  for j = 0, #b do row[j] = j end
  for i = 1, #a do
    local corner = row[0]
    row[0] = i
    for j = 1, #b do
      local same = a:byte(i) == b:byte(j) and 0 or 1
      corner, row[j] = row[j], math.min(row[j] + 1, row[j - 1] + 1, corner + same)
    end
  end
  return row[#b]
end

-- The closest names among the vehicles that SixM can create, after those the server found by the name shown in
-- the game. None: no name looks like it.
local function closeNames(name, first)
  name = name:lower()
  local found = {}
  for _, v in ipairs(SixM and SixM.Vehicles and SixM.Vehicles() or {}) do
    -- The beginning of a name is enough: "vola" finds "volatus".
    local d = #name >= 3 and v:find(name, 1, true) == 1 and 0 or distance(name, v)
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

-- A vehicle, or a ready look of one ("cheetah2_excon_artpuzzle_preset1"): SixM finds its vehicle itself.
function actions.car(name, first)
  name = tostring(name)
  local look = name:find('_preset%d*$') ~= nil
  local model = look and name or GetHashKey(name)
  if not look and (IsModelInCdimage(model) == false or IsModelAVehicle(model) == false) then
    local names = closeNames(name, first)
    if #names == 0 then return ZEX.Notify(T('unknown_vehicle', name), 'error') end
    return ZEX.Notify(T('unknown_vehicle_close', name, table.concat(names, ', ')), 'error', 8)
  end
  RequestModel(model)
  local stop = GetGameTimer() + 5000
  while not look and not HasModelLoaded(model) do
    if GetGameTimer() > stop then return ZEX.Notify(T('vehicle_failed'), 'error') end
    Wait(50)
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
  if not v or v == 0 then   -- the reason of SixM, or where it wrote it
    return ZEX.Notify(T('vehicle_failed') .. ' ' .. (type(why) == 'string' and why or T('vehicle_console')), 'error', 8)
  end
  SetVehicleOnGroundProperly(v)
  SetPedIntoVehicle(ped, v, -1)
end

function actions.dv()
  local ped = PlayerPedId()
  local here, chosen = GetEntityCoords(ped), myVehicle()
  if chosen then
    SetEntityCoords(ped, here.x + 2.5, here.y, here.z + 0.5, false, false, false, false)
    Wait(100)
  else
    local closest = 6.0
    for _, v in ipairs(GetGamePool('CVehicle') or {}) do
      local d = #(GetEntityCoords(v) - here)
      if d < closest then chosen, closest = v, d end
    end
  end
  if not chosen then return ZEX.Notify(T('no_vehicle'), 'error') end
  local id = SixM.GetVehicleNetworkId and SixM.GetVehicleNetworkId(chosen) or 0
  if id == 0 then DeleteVehicle(chosen) else TriggerServerEvent('zex:dv', id) end   -- 0: only in this game
end

function actions.dvHere(id)
  local v = SixM.GetVehicleFromNetworkId(id)
  if v and v ~= 0 then DeleteVehicle(v) end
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
  if flying then flying = false; ghost(myVehicle() or PlayerPedId(), false) end
end)
