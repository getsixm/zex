-- Death, in the game of the player. The server decides; here we show the wait and keep them down.
-- The death screen is another resource (Config.Resources.Death: zex_death). Without it nothing is shown, no key gets
-- the player up and they stay down.
--
--   zex:onDeath { mode, key, keyAfter, autoAfter, back }   the player is down
--   zex:onDeathText (text, title)                          what to show, at each change; CancelEvent(): you show it
--   zex:onRespawn { x, y, z, h }                           they are up
local T = ZEX.Text
local down              -- what the server said; nil: alive
local held = false      -- kept still by us: down for the server, alive for the game
local dressing = false  -- their character is being put on: zex_character says when it starts and ends
AddEventHandler('zex:onCharacterReady', function(yes) dressing = yes == false end)

local function deadInGame()
  return IsEntityDead(PlayerPedId()) == true or IsPlayerDead(PlayerId()) == true
end

ZEX.Publish('IsDead', function() return down ~= nil or deadInGame() end)

local function keyName(key)
  local name = tostring(GetControlInstructionalButton(0, key, true)):gsub('^t_', '')
  return (name == '' or name == '?') and 'E' or name
end

local function textFor(d, waited, key)
  if d.mode == 'script' then return T('death_script') end
  local auto = d.autoAfter > 0 and math.max(0, math.ceil(d.autoAfter - waited))
  if waited < d.keyAfter then
    if auto and d.autoAfter <= d.keyAfter then return T('death_auto', auto) end
    return T('death_wait', math.ceil(d.keyAfter - waited))
  end
  if auto then return T('death_key_auto', key or keyName(d.key), auto) end
  return T('death_key', key or keyName(d.key))
end

-- The screen is not ready: the help of the game. To repeat before it fades.
local function help(text)
  BeginTextCommandDisplayHelp('STRING')
  AddTextComponentSubstringPlayerName(text)
  EndTextCommandDisplayHelp(0, false, false, 400)
end

RegisterNetEvent('zex:death', function(d)
  if down and down.since == d.since then return end
  down = d
  while not ZEX.InWorld() do
    Wait(100)
    if down ~= d then return end
  end
  -- Back in the game, dead: laid down once the loading screen is gone and the clothes are on. An older SixM dresses them
  -- after the loading screen: until then they cannot move.
  local last = GetGameTimer() + 60000
  while d.back and dressing and not deadInGame() and GetGameTimer() < last do
    DisableAllControlActions(0)
    Wait(0)
    if down ~= d then return end
  end
  TriggerEvent('zex:onDeath', { mode = d.mode, key = d.key, keyAfter = d.keyAfter, autoAfter = d.autoAfter, back = d.back })
  local start, next, said, shown, asked = GetGameTimer(), 0, nil, false, -1000
  local laid   -- when this player, back in the world standing, was laid down
  while down == d do
    local screen = ZEX.Provider('Death') ~= nil
    local t = GetGameTimer()
    local waited = (t - start) / 1000
    local standing = not deadInGame()
    if standing then DisableAllControlActions(0) end
    if t >= next then
      next = t + 250
      if standing then
        local ped = PlayerPedId()
        if not laid then
          laid = t
          SetEntityHealth(ped, 0)
        elseif t - laid >= 500 then   -- still standing: held in place. Never before, a frozen body cannot fall.
          held = true
          FreezeEntityPosition(ped, true)
        end
      end
      local text = textFor(d, waited)
      if not screen then said, shown = nil, true
      elseif text ~= said then said, shown = text, TriggerEvent('zex:onDeathText', text, T('death_title')) end
      if not shown then help(d.key == 38 and textFor(d, waited, '~INPUT_CONTEXT~') or text) end
    end
    if screen and d.mode ~= 'script' and waited >= d.keyAfter and t - asked >= 1000 and not IsNuiFocused() and IsControlJustPressed(0, d.key) then
      asked = t
      TriggerServerEvent('zex:askRevive')
    end
    Wait((screen or standing) and 0 or 250)   -- a key is read at each image; only while the player is down
  end
end)

-- The order of the server. No place: where they are, and then no black screen. The same order can come again: the server
-- does not see a player hidden from the others. It is told, and nothing is done twice.
local done
RegisterNetEvent('zex:revive', function(o)
  if o.n and o.n == done and not deadInGame() then return TriggerServerEvent('zex:revived', o.n) end
  down, done = nil, o.n
  local ped = PlayerPedId()
  local p = GetEntityCoords(ped)
  local place = { x = o.x or p.x, y = o.y or p.y, z = o.z or p.z, h = o.h or GetEntityHeading(ped) }
  if o.x then
    DoScreenFadeOut(300)
    local stop = GetGameTimer() + 600
    while not IsScreenFadedOut() and GetGameTimer() < stop do Wait(0) end
  end
  if deadInGame() then
    NetworkResurrectLocalPlayer(place.x + 0.0, place.y + 0.0, place.z + 0.0, place.h + 0.0, true, false)
  elseif o.x then
    SetEntityCoords(ped, place.x + 0.0, place.y + 0.0, place.z + 0.0, false, false, false, false)
    SetEntityHeading(ped, place.h + 0.0)
  end
  ped = PlayerPedId()
  ClearPedTasksImmediately(ped)
  local max = GetEntityMaxHealth(ped)
  SetEntityHealth(ped, o.health or max > 0 and max or 200)
  if held then
    held = false
    FreezeEntityPosition(ped, false)
  end
  Wait(100)
  if o.x then DoScreenFadeIn(500) end
  if o.n and not deadInGame() then TriggerServerEvent('zex:revived', o.n) end
  TriggerEvent('zex:onRespawn', place)
end)

AddEventHandler('onClientResourceStop', function(resource)
  if resource == GetCurrentResourceName() and held then FreezeEntityPosition(PlayerPedId(), false) end
end)
