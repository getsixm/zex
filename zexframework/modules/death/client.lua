-- Death, in the game of the player. The server decides; here we show the wait and keep them down.
-- The death screen is another resource (Config.Resources.Death: zex_death). Without it nothing is shown, no key gets
-- the player up and they stay down.
--
--   zex:onDeath { mode, key, keyAfter, autoAfter, back }   the player is down
--   zex:onDeathText (text, title, parts, key)              what to show, at each change; CancelEvent(): you show it. parts: the
--                                                          same sentence with \1 where the key goes; nil while there is no key
--   zex:onRespawn { x, y, z, h }                           they are up
local T = ZEX.Text
local down              -- what the server said; nil: alive
local helped = 0        -- someone helps them up, until then (ZEX.HoldDeath)
local allowed = 0       -- the server lets another script get them up, until then (ZEX.AllowRevive)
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
  if GetGameTimer() < helped then return T('death_helped') end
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

local function letGo()
  ZEX.LetGo()   -- still held after a move, the ground was not there
  if held then
    held = false
    FreezeEntityPosition(PlayerPedId(), false)
  end
end

-- Another script got them up, and the server had said so.
local function over()
  if not down then return end
  down, helped, allowed = nil, 0, 0
  letGo()
  local ped = PlayerPedId()
  local p = GetEntityCoords(ped)
  TriggerEvent('zex:onRespawn', { x = p.x, y = p.y, z = p.z, h = GetEntityHeading(ped) })
end
RegisterNetEvent('zex:deathOver', over)

RegisterNetEvent('zex:death', function(d)
  if down and down.since == d.since then return end
  down, allowed = d, d.allowed and GetGameTimer() + d.allowed or 0
  letGo()   -- a new death: a frozen body cannot fall
  while not ZEX.InWorld() do
    Wait(100)
    if down ~= d then return end
  end
  -- Back in the game, dead: laid down once the loading screen is gone and the clothes are on. An older ZexM dresses them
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
    if standing and t < allowed then
      TriggerServerEvent('zex:upAllowed')   -- the server does not see a player hidden from the others
      return over()
    end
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
      elseif text ~= said then
        local parts = textFor(d, waited, '\1')
        local key = parts ~= text and keyName(d.key) or nil
        said, shown = text, TriggerEvent('zex:onDeathText', text, T('death_title'), key and parts, key)
      end
      if not shown then help(d.key == 38 and textFor(d, waited, '~INPUT_CONTEXT~') or text) end
    end
    if screen and d.mode ~= 'script' and waited >= d.keyAfter and t - asked >= 1000 and not IsNuiFocused() and IsControlJustPressed(0, d.key) then
      asked = t
      TriggerServerEvent('zex:askRevive')
    end
    Wait((screen or standing) and 0 or 250)   -- a key is read at each image; only while the player is down
  end
end)

-- SixM.RevivePlayer, called by any resource of the server: they are not laid down again.
AddEventHandler('sixm:beingRevived', function() if down then allowed = GetGameTimer() + 15000 end end)

RegisterNetEvent('zex:reviveAllowed', function(ms) allowed = GetGameTimer() + ms end)

RegisterNetEvent('zex:deathHeld', function(seconds)
  helped = GetGameTimer() + seconds * 1000
  if down and seconds > 0 and not ZEX.Provider('Death') then ZEX.Notify(T('death_helped'), 'info') end
end)

-- The order of the server. No place: where they are, and then no black screen. The same order can come again: the server
-- does not see a player hidden from the others. It is told, and nothing is done twice.
local done, black
RegisterNetEvent('zex:revive', function(o)
  if o.n and o.n == done and not deadInGame() then return TriggerServerEvent('zex:revived', o.n) end
  down, done, helped, allowed = nil, o.n, 0, 0
  local ped = PlayerPedId()
  local p = GetEntityCoords(ped)
  local place = { x = o.x or p.x, y = o.y or p.y, z = o.z or p.z, h = o.h or GetEntityHeading(ped) }
  if o.x then
    black = true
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
  -- health counts out of 200, the game out of its own maximum (100, 170...): the same share of it.
  max = max > 0 and max or 200
  SetEntityHealth(ped, o.health and math.max(1, math.floor(o.health * max / 200 + 0.5)) or max)
  letGo()
  -- Far away, the game shows the place before it is there: no ground under the feet, then a blurry one. They are held and the
  -- screen stays black until the ground is solid, then for Config.Death.Black seconds: ZexM has no signal for the rest.
  local far = o.x and ZEX.HoldForGround(p, place)
  Wait(100)
  if o.n and not deadInGame() then TriggerServerEvent('zex:revived', o.n) end
  TriggerEvent('zex:onRespawn', place)
  if o.x then
    if far then
      ZEX.WaitForGround()
      Wait(math.floor((o.black or 0) * 1000))
    end
    black = nil
    DoScreenFadeIn(500)
  end
end)

AddEventHandler('onClientResourceStop', function(resource)
  if resource ~= GetCurrentResourceName() then return end
  if held then FreezeEntityPosition(PlayerPedId(), false) end
  if black then DoScreenFadeIn(0) end
end)
