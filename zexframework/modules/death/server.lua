-- Death. The server decides: dead or alive, since when, where, and who gets up.
--
--   ZEX.IsDead(id)                                true or false
--   ZEX.GetDeath(id)                              { since, seconds, x, y, z, h, cause, killer, killerName, killerId, weapon, part, distance, back }, or nil
--   ZEX.KnockDown(id, { cause = , killer = })     puts a player down
--   ZEX.Revive(id, { x, y, z, h }, health)        gets them up; no place: where they are, or their last ground if they are under the map
--   ZEX.AllowRevive(id)                          your own script is about to get them up in their game: ZEX follows
--   ZEX.HoldDeath(id, seconds)                    someone helps them: they do not get up alone before, nor with the key; 0: stop waiting
-- KnockDown, Revive, AllowRevive and HoldDeath return true, or false and why: 'left', 'alive', 'dead', 'point', 'disabled'.
--
--   zex:playerDied (id, death)        death.back = true: they left dead and just came back
--   zex:playerRevived (id, place)     place is nil when they get up where they are
--
-- The wait, the key and the place of Config.Death only count while the resource of Config.Resources.Death runs
-- (zex_death, or yours). Without it nothing is shown, and nobody stays on the ground for ever:
-- after NoScreenAfter seconds they get up at Config.Start (or at the place of Mode), and who leaves dead comes back alive there.
-- NoScreenAfter = 0, or Mode = 'script': only /revive or a script gets them up.
--
-- The state is kept in the database: with a death screen or a script, who leaves dead comes back dead.
local Players, S, H = ZEX.Players, ZEX.Saving, ZEX.History
local M = Players.Methods
local C, ON = Config.Death, ZEX.Module('death')
local D = {}
ZEX.Death = D

local states = {}   -- id → what GetDeath returns, plus at (when the wait began), nil until they are in the world
local orders = {}   -- id → { n, place, health, tries, next, done }: told to get up, the server has not seen them up yet
local number = 0    -- of the last order
local early = {}    -- id → AllowRevive came before the server knew of the death: kept until then
local seen = {}     -- id → how many times in a row the server read them dead
local shots = {}    -- id → the bullet that killed them, until the server reads them dead: { at, cause, weapon, part, distance, killer… }

-- What the server reads: true dead, false alive, nil not known.
local function readDead(src)
  local ped = GetPlayerPed(src)
  if not ped or ped == 0 or not DoesEntityExist(ped) then return nil end
  return GetEntityHealth(ped) <= 0
end

local KEPT = { 'since', 'x', 'y', 'z', 'h', 'cause', 'killer', 'killerName', 'weapon', 'part', 'distance' }
local function store(src)
  local s = Players.Session(src)
  if not s then return end
  local st, d = states[src], nil
  if st then
    d = {}
    for _, k in ipairs(KEPT) do d[k] = st[k] end
    if st.safe then d.x, d.y, d.z, d.h = st.safe.x, st.safe.y, st.safe.z, st.safe.h end
  end
  if d == nil and s.record.death == nil then return end
  s.record.death = d
  S.Change(s.record)
end

-- Dead under the map or in the water (s.lost): they come back at their last ground, else at the arrival point. st.x, y, z stay
-- where they really are, for the doctors. st.safe: where the database says.
local function safePlace(s) return s and s.lost and (Players.Ground(s) or ZEX.StartPoint()) or nil end
function D.Lost(s)
  local st = states[s.src]
  if st and not st.safe then st.safe = safePlace(s); store(s.src) end
end
-- Moved by ZEX while they are dead (modules/spawn): they come back there.
function D.Moved(src, p)
  if states[src] then states[src].safe, states[src].check = ZEX.Copy(p), nil; store(src) end
end
-- They came back dead at a place that may have had no ground (D.Check): where their game put them is kept instead.
function D.Check(src) if states[src] then states[src].check = true end end
function D.OnGround(s, p)
  if states[s.src] and states[s.src].check then D.Moved(s.src, p) end
end

-- The bullet that has just killed them, once: an older one has nothing to do with this death.
local SHOT = 5000   -- milliseconds
local function bullet(src)
  local shot = shots[src]
  shots[src] = nil
  return shot and GetGameTimer() - shot.at < SHOT and shot or nil
end

local function view(st)
  local d = { seconds = math.max(0, os.time() - st.since), back = st.back, killerId = st.killerId }   -- killerId: of now, never kept
  for _, k in ipairs(KEPT) do d[k] = st[k] end
  return d
end

local ALLOWED, LATE = 15000, 3000   -- ZEX.AllowRevive: milliseconds to get up; the server sees it a little later than their game

-- Tells the game of the player: it shows the wait and keeps them down.
function D.Tell(src)
  local st = states[src]
  if not st then return end
  TriggerClientEvent('zex:death', src, { since = st.since, mode = C.Mode, key = C.Key, keyAfter = C.KeyAfter, autoAfter = C.AutoAfter, back = st.back,
    allowed = st.allowed and math.max(0, st.allowed - GetGameTimer() - LATE) or nil })
end

-- again: they were up and fall again, info is the death before.
local function down(src, info, again)
  local p, shot = Players.Where(src) or {}, bullet(src)
  if shot and (again or info.cause == nil and info.killer == nil) then
    shot.hold = info.hold
    info = shot
  elseif again and info.cause == 'shot' then
    info = { hold = info.hold }   -- the bullet was for the death before
  end
  orders[src], seen[src] = nil, 0
  states[src] = { since = os.time(), at = GetGameTimer(), x = p.x, y = p.y, z = p.z, h = p.h,
    cause = info.cause, killer = info.killer, killerName = info.killerName, killerId = info.killerId, weapon = info.weapon, part = info.part, distance = info.distance,
    hold = info.hold, safe = safePlace(Players.Session(src)) }
  if early[src] and GetGameTimer() < early[src] then states[src].allowed = GetGameTimer() + ALLOWED + LATE end
  early[src] = nil
  store(src)
  D.Tell(src)
  TriggerEvent('zex:playerDied', src, view(states[src]))
end

-- Getting up ----------------------------------------------------------------------------------------

local function send(src, o)
  local p = o.place
  if p then SixM.AllowPlayerTeleport(src, p.x, p.y, p.z) end
  if SixM.AllowHealing then SixM.AllowHealing(src, 10) end   -- their health goes back up
  TriggerClientEvent('zex:revive', src, { x = p and p.x, y = p and p.y, z = p and p.z, h = p and p.h, black = C.Black, health = o.health, n = o.n })
end

-- Under the map there is nothing to stand on: without a place, they get up at their last ground, else at the arrival point.
local function outOfTheVoid(src)
  local s = Players.Session(src)
  return s and s.record and s.lost == 'under' and ZEX.Place(Players.Ground(s) or ZEX.StartPoint()) or nil
end

local function revive(src, place, health)
  src = math.tointeger(tonumber(src))
  if not src or not DoesPlayerExist(src) then return false, 'left' end
  if orders[src] and not orders[src].done or not states[src] and readDead(src) ~= true then return false, 'alive' end
  local p = place ~= nil and ZEX.Place(place) or nil
  if place ~= nil and not p then return false, 'point' end
  p = p or outOfTheVoid(src)
  health = tonumber(health)
  number = number + 1
  local o = { n = number, place = p, health = health and math.max(1, math.min(200, math.floor(health))) or nil, tries = 1, next = GetGameTimer() + 8000 }
  -- From here they are alive for ZEX: a second request is refused.
  states[src], shots[src] = nil, nil
  if ON then orders[src] = o end
  store(src)
  send(src, o)
  TriggerEvent('zex:playerRevived', src, ZEX.Copy(p))
  return true
end
ZEX.Publish('Revive', revive)
function M.revive(s, place, health)
  if not M.isOnline(s) then return false, 'left' end
  return revive(s.src, place, health)
end

ZEX.Publish('IsDead', function(src)
  src = math.tointeger(tonumber(src))
  if not src then return false end
  if ON then return states[src] ~= nil end
  return DoesPlayerExist(src) and readDead(src) == true
end)
function M.isDead(s) return ZEX.IsDead(s.src) end

ZEX.Publish('GetDeath', function(src)
  local st = states[math.tointeger(tonumber(src)) or 0]
  return st and view(st) or nil
end)
function M.getDeath(s) return ZEX.GetDeath(s.src) end

ZEX.Publish('KnockDown', function(src, info)
  if not ON then return false, 'disabled' end
  src = math.tointeger(tonumber(src))
  if not src or not DoesPlayerExist(src) then return false, 'left' end
  if states[src] then return false, 'dead' end
  info = type(info) == 'table' and info or {}
  local killer = math.tointeger(tonumber(info.killer))
  if killer and not DoesPlayerExist(killer) then killer = nil end
  down(src, { cause = info.cause ~= nil and ZEX.CleanText(info.cause, 64) or nil,
    killer = killer and Players.Identifier(killer), killerName = killer and ZEX.CleanText(GetPlayerName(killer), 64), killerId = killer })
  return true
end)
-- Another script gets them up in their game (NetworkResurrectLocalPlayer): its server side says it here first, then sends its
-- event. Said by the server only: a game that gets up by itself is still refused.
ZEX.Publish('AllowRevive', function(src)
  if not ON then return false, 'disabled' end
  src = math.tointeger(tonumber(src))
  if not src or not DoesPlayerExist(src) then return false, 'left' end
  local t = GetGameTimer()
  if not states[src] then
    if orders[src] or readDead(src) ~= true then   -- alive, or dead since so little that the server does not know yet
      early[src] = t + LATE
      return false, 'alive'
    end
    down(src, {})
  end
  local st = states[src]
  if not st then return false, 'alive' end   -- a script got them up at once
  st.allowed = t + ALLOWED + LATE
  TriggerClientEvent('zex:reviveAllowed', src, ALLOWED)
  return true
end)

-- While someone helps them, ZEX does not get them up alone. 120 seconds at most: a script that stops blocks nobody.
-- One wait at a time, never made longer, and one second free after each: helping again and again keeps nobody down.
-- false, 'held': someone helps them already, or just did. Then there is nothing to give back.
ZEX.Publish('HoldDeath', function(src, seconds)
  src = math.tointeger(tonumber(src))
  local st = src and states[src]
  if not st then return false, 'alive' end
  seconds = tonumber(seconds) or 0
  seconds = seconds > 0 and math.min(seconds, 120) or 0
  local t = GetGameTimer()
  if seconds > 0 then
    if st.hold and t < st.hold + 1000 then return false, 'held' end
    st.hold = t + seconds * 1000
  elseif st.hold and t < st.hold then st.hold = t end
  TriggerClientEvent('zex:deathHeld', src, seconds)
  return true
end)

function M.knockDown(s, info)
  if not M.isOnline(s) then return false, 'left' end
  return ZEX.KnockDown(s.src, info)
end

-- No death screen and no script that decides: ZEX gets them up alone.
local function alone() return C.NoScreenAfter > 0 and C.Mode ~= 'script' and not ZEX.Provided('Death') end

-- Where config.lua says they get up. nil: where they are.
local function chosenPlace(st)
  if C.Mode == 'spot' then return alone() and ZEX.StartPoint() or nil end
  local best, closest = C.Places[1], math.huge
  if C.Mode == 'nearest' and st.x then
    for _, p in ipairs(C.Places) do
      local d = #(vector3(p.x, p.y, p.z) - vector3(st.x, st.y, st.z))
      if d < closest then best, closest = p, d end
    end
  end
  return best
end

-- Leaving and coming back ---------------------------------------------------------------------------

-- Their record is read. They left dead: they are still dead.
function D.Restore(s)
  if s.record.mended then
    s.record.mended = nil
    S.Change(s.record)
  end
  if not ON then s.record.death = nil return end
  if states[s.src] then return store(s.src) end   -- died while the database did not answer
  local d = s.record.death
  if not d then return end
  if s.late then return store(s.src) end   -- they have been playing for a while: too late to put them down
  if alone() then   -- nobody would get them up: they come back alive, where they would have got up
    local p = chosenPlace(d)
    s.record.position = { x = p.x, y = p.y, z = p.z, h = p.h }
    return store(s.src)
  end
  local st = { since = math.tointeger(d.since) or os.time(), back = true }
  for _, k in ipairs(KEPT) do st[k] = st[k] or d[k] end
  states[s.src] = st
end

-- Where a player who comes back dead must be.
function D.Place(src)
  return states[src] and ZEX.Place(states[src].safe or states[src]) or nil
end

-- They leave in the instant of their death, before the second reading: it counts.
function D.Leaving(s)
  if not ON or states[s.src] or orders[s.src] or not s.inGame then return end
  if (seen[s.src] or 0) > 0 or readDead(s.src) == true then
    local p, shot = Players.Where(s.src) or s.record.position or {}, bullet(s.src) or {}
    states[s.src] = { since = os.time(), x = p.x, y = p.y, z = p.z, h = p.h, cause = shot.cause, killer = shot.killer, killerName = shot.killerName,
      weapon = shot.weapon, part = shot.part, distance = shot.distance, safe = safePlace(s) }
    store(s.src)
  end
end
function D.Forget(src) states[src], orders[src], seen[src], early[src], shots[src] = nil, nil, nil, nil, nil end

if not ON then return end

-- A bullet of another player killed them (set 6m_synchro_degats 1). ZexM says nothing of the fists, the cars, the falls and the
-- explosions: those deaths have no cause. The death itself still comes from what the server reads.
AddEventHandler('sixm:playerKilled', function(victim, shooter, d)
  victim, shooter = math.tointeger(tonumber(victim)), math.tointeger(tonumber(shooter))
  if not victim or not DoesPlayerExist(victim) or type(d) ~= 'table' then return end
  local by = shooter and DoesPlayerExist(shooter) and shooter or nil
  local far = tonumber(d.distance)
  shots[victim] = { at = GetGameTimer(), cause = 'shot', weapon = tostring(d.weaponName or d.weapon or ''), part = d.part, distance = far and math.floor(far * 10 + 0.5) / 10,
    killer = by and Players.Identifier(by), killerName = by and ZEX.CleanText(GetPlayerName(by), 64), killerId = by }
end)

-- Every moment --------------------------------------------------------------------------------------

-- At the hospital, they are with everyone again. Where they fell, they stay in their instance.
local function getUp(src, st)
  local p = chosenPlace(st)
  if revive(src, p) and p then ZEX.LeaveInstance(src) end
end

local function name(src) return ('%s (%d)'):format(GetPlayerName(src), src) end

-- The player asks. The server checks the wait, and chooses the place.
RegisterNetEvent('zex:askRevive', function()
  local src = source
  local st = states[src]
  if not st or not st.at or st.allowed or C.Mode == 'script' or not ZEX.Provided('Death') then return end
  if GetGameTimer() - st.at < C.KeyAfter * 1000 or st.hold and GetGameTimer() < st.hold then return end
  getUp(src, st)
end, { debit = 2 })

-- Their game got them up. The server may still read them dead: nothing is received from a player hidden from the others.
local UNSEEN = 60000   -- milliseconds: after that, dead means that they died again
RegisterNetEvent('zex:revived', function(n)
  local o = orders[source]
  if o and o.n == n then o.done = o.done or GetGameTimer() end
end, { debit = 2 })

-- Up in their game, by a script that the server announced: alive for ZEX too. The old wait goes with the old death.
-- told: their game said it. The server may still read them dead, as after ZEX.Revive.
local function accept(src, told)
  states[src], seen[src], shots[src] = nil, 0, nil
  if told then
    number = number + 1
    orders[src] = { n = number, done = GetGameTimer() }
  end
  store(src)
  TriggerClientEvent('zex:deathOver', src)
  TriggerEvent('zex:playerRevived', src)
end
-- SixM.RevivePlayer, called by any resource. Without 'script', their game got up by itself: refused as before.
AddEventHandler('sixm:playerRevived', function(src, by)
  if by == 'script' and states[src] then accept(src, true) end
end)
RegisterNetEvent('zex:upAllowed', function()
  local st = states[source]
  if st and st.allowed and GetGameTimer() < st.allowed then accept(source, true) end
end, { debit = 2 })

local function follow(src, t)
  local dead, o, st = readDead(src), orders[src], states[src]
  if o then
    if dead == false or o.done and t - o.done > UNSEEN then
      orders[src], seen[src] = nil, 0
    elseif not o.done and t >= o.next then
      if o.tries >= 3 then
        orders[src] = nil
        print(('^3%s: their game did not get them up after 3 tries. They are dead again.^7'):format(name(src)))
      else
        o.tries, o.next = o.tries + 1, t + 8000
        send(src, o)
      end
    end
  elseif not st then
    seen[src] = dead == true and (seen[src] or 0) + 1 or 0
    if seen[src] >= 2 then down(src, {}) end
  else
    if not st.at then   -- came back dead, and is now in the world: the wait starts again
      st.at = t
      TriggerEvent('zex:playerDied', src, view(st))
      if states[src] ~= st then return end
    end
    -- Dead for the server, alive in their game: another script, or a changed game.
    if dead == false and st.allowed then return accept(src) end
    if st.allowed and t >= st.allowed then   -- the script did not get them up
      st.allowed = nil
      D.Tell(src)
    end
    -- They were up for a second or more, and fall again: a new death, with a wait of its own.
    if dead == true and st.body and st.alive >= 4 then
      down(src, st, true)
      local new = states[src]   -- nil: a script got them up at once
      if new then new.body, new.alive, new.said = true, 0, st.said end
      return
    end
    if dead == true then st.body, st.alive = true, 0 elseif dead == false then st.alive = (st.alive or 0) + 1 end
    if st.body and st.alive >= 4 and not st.said then
      st.said = true
      print(('^3%s got up without ZEX. They stay down until "revive %d" or the end of the wait. If one of your scripts did it, write this in its server side, just before: exports.zexframework:AllowRevive(id)^7'):format(name(src), src))
      H.Note({ action = 'up without ZEX', src = src, details = 'alive in their game, dead for the server', refused = true })
    end
    if st.allowed or st.hold and t < st.hold then return end   -- ZEX.AllowRevive, ZEX.HoldDeath
    local waited = (t - st.at) / 1000
    local screen = ZEX.Provided('Death')
    if screen and C.Mode ~= 'script' then
      if C.AutoAfter > 0 and waited >= C.AutoAfter then getUp(src, st) end
    elseif alone() then
      if waited >= C.NoScreenAfter then getUp(src, st) end
    elseif waited >= (st.warnAt or C.WarnAfter) then
      st.warnAt = waited + 600
      print(('^3%s has been down for %d s and no resource got them up. %s: a resource must call ZEX.Revive(%d). Right now, you can write: revive %d^7'):format(
        name(src), math.floor(waited), screen and 'Death.Mode is \'script\'' or 'No death script is running', src, src))
    end
  end
end

CreateThread(function()
  while true do
    Wait(250)
    local t = GetGameTimer()
    for src in pairs(ZEX.Copy(Players.inGame)) do
      if DoesPlayerExist(src) then follow(src, t) end
    end
  end
end)
