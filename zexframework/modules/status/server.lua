-- Hunger and thirst: from 100 (full) to 0. The server decides, the database keeps them, a player's game only shows them.
--
--   ZEX.GetStatus(id, name)              the value, or nil ('hunger' or 'thirst')
--   ZEX.SetStatus(id, name, value)       0 to 100
--   ZEX.AddStatus(id, name, amount)      ZEX.RemoveStatus(id, name, amount)
-- They return true and the new value, or false and why: 'left', 'status', 'amount', 'disabled'.
--   zex:statusChanged (id, name, value, change)
local Players, S = ZEX.Players, ZEX.Saving
local M = Players.Methods
local C, ON = Config.Status, ZEX.Module('status')
local T = ZEX.Text
local STEP = 10                 -- seconds between two losses
local NAMES = { hunger = 'Hunger', thirst = 'Thirst' }
local LOW = 20                  -- the player is told once under this value
local SAY = { hunger = { low = 'hunger_low', empty = 'hunger_empty' }, thirst = { low = 'thirst_low', empty = 'thirst_empty' } }

local function setting(name) return C[NAMES[name]] end
local function enabled(name) return ON and NAMES[name] ~= nil and setting(name).Enabled end
local function clamp(v) return math.max(0.0, math.min(100.0, v)) end
local function round(v) return math.floor(v * 10 + 0.5) / 10 end

-- The values of a record: what the database had, the full value for a new character.
local function of(r)
  if type(r.status) ~= 'table' then r.status = {} end
  for name in pairs(NAMES) do
    local v = tonumber(r.status[name])
    r.status[name] = v and v == v and clamp(v) or 100.0
  end
  return r.status
end

-- What the game of the player receives: the statuses that are on, rounded.
local function view(r)
  local l = {}
  for name, v in pairs(of(r)) do if enabled(name) then l[name] = round(v) end end
  return l
end

local function tell(s) TriggerClientEvent('zex:status', s.src, view(s.record)) end

local function warn(s, name, before, after)
  if after <= 0 and before > 0 then
    if setting(name).Damage > 0 then ZEX.Notify(s.src, T(SAY[name].empty), 'error', 8) end
  elseif after < LOW and before >= LOW then
    ZEX.Notify(s.src, T(SAY[name].low), 'info', 6)
  end
end

-- delay: when to write it; each loss waits a minute, a change from a script is written at once.
local function change(s, name, value, delay)
  local st = of(s.record)
  local before, after = st[name], clamp(value)
  if after == before then return true, round(after) end
  st[name] = after
  S.Change(s.record, delay)
  tell(s)
  warn(s, name, before, after)
  TriggerEvent('zex:statusChanged', s.src, name, round(after), round(after - before))
  return true, round(after)
end

local function session(src)
  return Players.Session(math.tointeger(tonumber(src)) or -1)
end

local function set(src, name, value)
  local s = session(src)
  if not s then return false, 'left' end
  if not NAMES[name] then return false, 'status' end
  if not enabled(name) then return false, 'disabled' end
  value = tonumber(value)
  if not value or value ~= value then return false, 'amount' end
  return change(s, name, value)
end

ZEX.Publish('GetStatus', function(src, name)
  local s = session(src)
  return s and enabled(name) and round(of(s.record)[name]) or nil
end)
-- Every status that is on: { hunger = 80, thirst = 65 }, or nil.
ZEX.Publish('GetStatuses', function(src)
  local s = session(src)
  return s and view(s.record) or nil
end)
ZEX.Publish('SetStatus', set)
ZEX.Publish('AddStatus', function(src, name, amount)
  local s = session(src)
  if not s then return false, 'left' end
  amount = tonumber(amount)
  if not amount or amount ~= amount or amount < 0 then return false, 'amount' end
  return set(src, name, (NAMES[name] and of(s.record)[name] or 0) + amount)
end)
ZEX.Publish('RemoveStatus', function(src, name, amount)
  local s = session(src)
  if not s then return false, 'left' end
  amount = tonumber(amount)
  if not amount or amount ~= amount or amount < 0 then return false, 'amount' end
  return set(src, name, (NAMES[name] and of(s.record)[name] or 0) - amount)
end)

function M.getStatus(s, name) return ZEX.GetStatus(s.src, name) end
function M.setStatus(s, name, value) return ZEX.SetStatus(s.src, name, value) end
function M.addStatus(s, name, amount) return ZEX.AddStatus(s.src, name, amount) end
function M.removeStatus(s, name, amount) return ZEX.RemoveStatus(s.src, name, amount) end

-- The game of the player gets them with the rest, and what to do at 0.
table.insert(Players.OnClient, function(s)
  if not ON then return end
  TriggerClientEvent('zex:statusRules', s.src, { every = C.DamageEvery, damage = { hunger = setting('hunger').Damage, thirst = setting('thirst').Damage },
    regen = C.Regen, regenEvery = C.RegenEvery, regenAbove = C.RegenAbove })
  tell(s)
end)

-- Going down: only in the world and alive. With zex_character, not before the character is created.
local function playing(s)
  if not s.inGame or ZEX.IsDead(s.src) then return false end
  return s.object.getIdentity() ~= nil or not ZEX.Provided('Character')
end
CreateThread(function()
  if not ON then return end
  while true do
    Wait(STEP * 1000)
    for _, s in ipairs(Players.Sessions()) do
      if playing(s) then
        for name in pairs(NAMES) do
          local per = setting(name).PerMinute
          if enabled(name) and per > 0 then change(s, name, of(s.record)[name] - per * STEP / 60, 60000) end
        end
      end
    end
  end
end)

-- Back on their feet: the values of Config.Status.AfterDeath. /heal fills them.
AddEventHandler('zex:playerRevived', function(src)
  local s = session(src)
  if not s or not ON or C.AfterDeath < 0 then return end
  for name in pairs(NAMES) do
    if enabled(name) and of(s.record)[name] < C.AfterDeath then change(s, name, C.AfterDeath) end
  end
end)
function ZEX.FillStatuses(src)
  for name in pairs(NAMES) do if enabled(name) then set(src, name, 100) end end
end
