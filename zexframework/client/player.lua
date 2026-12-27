-- What the game knows of its player. Only the server decides: changing these values here changes nothing.
local data

ZEX.Publish('GetPlayerData', function() return ZEX.Copy(data) end)
ZEX.Publish('IsPlayerLoaded', function() return data ~= nil end)

-- The first answer of the server: the language and the words.
local arrived, told = false, false
RegisterNetEvent('zex:settings', function(s)
  told = true
  ZEX.SetTexts(s.language, s.texts)
  if s.arrived then arrived = true end
end)

RegisterNetEvent('zex:loaded', function(d)
  data = d
  TriggerEvent('zex:onPlayerLoaded', ZEX.Copy(d))
end)

RegisterNetEvent('zex:account', function(account, balance, change)
  if not data then return end
  data.accounts[account] = balance
  TriggerEvent('zex:onAccountMoney', account, balance, change)
end)

RegisterNetEvent('zex:group', function(group)
  if not data then return end
  data.group = group
  TriggerEvent('zex:onGroup', group)
end)

RegisterNetEvent('zex:job', function(job)
  if not data then return end
  data.job = job
  TriggerEvent('zex:onJob', ZEX.Copy(job))
end)

RegisterNetEvent('zex:identity', function(identity)
  if not data then return end
  data.identity = identity
  TriggerEvent('zex:onIdentity', ZEX.Copy(identity))
end)

RegisterNetEvent('zex:heading', function(h) SetEntityHeading(PlayerPedId(), h) end)

-- Health, from 0 to 100, for a resource that shows it. Read from the game four times a second, and only once a
-- script has asked for it. Event zex:onHealth (health, change).
local health
local function readHealth()
  local ped = PlayerPedId()
  local now, max = GetEntityHealth(ped) or 0, GetEntityMaxHealth(ped) or 0
  if ZEX.IsDead() or now <= 0 then return 0 end
  return math.max(1, math.min(100, math.floor(now / (max > 0 and max or 200) * 100 + 0.5)))
end
ZEX.Publish('GetHealth', function()
  if health then return health end
  health = readHealth()
  CreateThread(function()
    while true do
      Wait(250)
      local now, old = readHealth(), health
      if now ~= old then
        health = now
        TriggerEvent('zex:onHealth', now, now - old)
      end
    end
  end)
  return health
end)

-- Questions to the server ---------------------------------------------------------------------------

local waiting, last = {}, 0

RegisterNetEvent('zex:answer', function(id, ok, ...)
  local p = waiting[id]
  waiting[id] = nil
  if p then p:resolve(ok and table.pack(...) or { n = 0 }) end
end)

-- local a, b = ZEX.AwaitServerCallback('name', ...): in a thread. Nothing if the server does not
-- answer in 10 s.
ZEX.Publish('AwaitServerCallback', function(name, ...)
  last = last + 1
  local id, p = last, promise.new()
  waiting[id] = p
  SetTimeout(10000, function()
    if waiting[id] then waiting[id] = nil; p:resolve({ n = 0 }) end
  end)
  TriggerServerEvent('zex:call', id, name, ...)
  local r = Citizen.Await(p)
  return table.unpack(r, 1, r.n)
end)

-- Arriving ------------------------------------------------------------------------------------------

-- Their character has a place in the world, even if the loading screen is still there.
function ZEX.IsPlaced()
  local ped = PlayerPedId()
  if not ped or ped == 0 then return false end
  local p = GetEntityCoords(ped)
  return math.abs(p.x) > 1.0 or math.abs(p.y) > 1.0
end

function ZEX.InWorld()
  if GetIsLoadingScreenActive() or (SixM.IsLoadingScreenShown and SixM.IsLoadingScreenShown()) then return false end
  return ZEX.IsPlaced()
end

-- True when they have arrived, camera included. Also true if ZEX restarted while they were playing.
-- Without a character yet, it is true under the loading screen: the creation screen gets ready there.
AddEventHandler('zex:onArrive', function() arrived = true end)
ZEX.Publish('HasArrived', function() return arrived and not GetIsLoadingScreenActive() and ZEX.IsPlaced() end)

-- The height of the ground below a place, false if there is none, nil if this ZexM does not say.
function ZEX.GroundBelow(p)
  local found, z = GetGroundZFor_3dCoord(p.x, p.y, p.z + 0.5, false)
  if found == false then found, z = GetGroundZFor_3dCoord(p.x, p.y, p.z + 2.0, false) end   -- their feet are in a slope
  if type(found) ~= 'boolean' then return nil end
  return found and type(z) == 'number' and z
end

-- Moved far away, the ground comes after them: let go at once, they fall through the map. They are held until it is there, 8 s at most.
-- ZEX.HoldForGround(from, to): right after the move. True when they are held; then ZEX.WaitForGround() waits and lets them go.
-- ZEX.LetGo(): at once (a new death: a frozen body cannot fall).
local FAR, NO_GROUND = 100.0, 8000   -- metres; milliseconds
local holding   -- the character held
function ZEX.LetGo()
  if not holding then return end
  if DoesEntityExist(holding) then FreezeEntityPosition(holding, false) end
  holding = nil
end
function ZEX.HoldForGround(from, to)
  local x, y = to.x - from.x, to.y - from.y
  if x * x + y * y < FAR * FAR then return false end
  ZEX.LetGo()
  holding = PlayerPedId()
  FreezeEntityPosition(holding, true)
  return true
end
function ZEX.WaitForGround()
  local mine, stop = holding, GetGameTimer() + NO_GROUND
  while mine and holding == mine and HasCollisionLoadedAroundEntity(mine) ~= true and GetGameTimer() < stop do Wait(50) end
  if holding == mine then ZEX.LetGo() end
end
AddEventHandler('onClientResourceStop', function(resource)
  if resource == GetCurrentResourceName() then ZEX.LetGo() end
end)

-- The server keeps where they leave: is there ground just below? A roof or a bridge is ground. Told when it changes.
local ON_FOOT, IN_VEHICLE = 3.0, 8.0   -- metres, from the middle of the character or of the vehicle
-- A place where nobody can come back. 'under': no ground below, under the level of the sea: they fell through the map. A metro or
-- a basement has a ground. 'water': they swim, or died in the water. before: the last answer, a body sinks to the bottom.
local SEA = -3.0
local function says(native, ped) return native ~= nil and native(ped) == true end
local function lostPlace(ped, p, z, air, before)
  if says(IsPedSwimming, ped) or says(IsPedSwimmingUnderWater, ped) then return 'water' end
  if IsEntityDead(ped) and (air or before == 'water') and says(IsEntityInWater, ped) then return 'water' end
  return z == false and p.z < SEA and 'under' or nil
end
local function followGround()
  local told, lost
  while true do
    local ped = PlayerPedId()
    local p = ZEX.IsPlaced() and GetEntityCoords(ped)
    local z = p and ZEX.GroundBelow(p)
    if z ~= nil and p then
      local inside = GetVehiclePedIsIn(ped, false)
      local air = not z or p.z - z > (inside and inside ~= 0 and IN_VEHICLE or ON_FOOT)
      local where = lostPlace(ped, p, z, air, lost)
      if air ~= told or where ~= lost then
        told, lost = air, where
        TriggerServerEvent('zex:air', air, where)
      end
    end
    Wait(500)
  end
end

CreateThread(function()
  Wait(0)   -- the other files of ZEX are loaded
  -- Already in the world when the scripts start: a cut, and the game joined again by itself. The server checks it.
  local here = ZEX.InWorld()
  TriggerServerEvent('zex:ready', here)
  -- After a cut, the game joins again by itself under another number, and this message can be lost: without it, their data is
  -- never read. Said again until it is here, less and less often: the database may be off.
  CreateThread(function()
    local wait = 10000
    while true do
      Wait(wait)
      if told and data then return end
      TriggerServerEvent('zex:ready', here)
      if ZEX.InWorld() then TriggerServerEvent('zex:inGame') end
      wait = math.min(wait * 2, 60000)
    end
  end)
  while not ZEX.InWorld() do Wait(500) end
  TriggerServerEvent('zex:inGame')
  followGround()
end)
