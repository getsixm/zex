-- The floors of the elevators: their names, and who may go there. ZexM moves them, here we only say no.
--   Config.Elevators = {
--     { at = vector3(…), floors = { [1] = 'Garage', [5] = { name = 'Police', access = { job = 'police', grade = 2 } }, [6] = false } },
--   }
-- An elevator that is not written works too: every floor, with its number.
if not ZEX.Module('elevators') then return end
local NEAR = 6.0   -- metres, seen from above: from `at` to the elevator
local BODY = 1.0   -- metres: the coordinates of a player are above their feet

-- Read once. A line with a mistake is said, and its floor stays closed: never open to all because of a typing mistake.
local lifts = {}
local function wrong(text) ZEX.SayMistake('config.lua', { 'Elevators' }, 'Config.Elevators: ' .. text) end
for _, e in pairs(Config.Elevators) do
  local at = type(e) == 'table' and e.at
  if (type(at) ~= 'table' and type(at) ~= 'vector3') or not tonumber(at.x) or not tonumber(at.y) or type(e.floors) ~= 'table' then
    wrong('a line is ignored, write { at = vector3(x, y, z), floors = { [1] = \'Garage\' } }.')
  else
    local floors = {}
    for n, f in pairs(e.floors) do
      local good = f == false or type(f) == 'string' or type(f) == 'table' and (f.name == nil or type(f.name) == 'string')
      for key in pairs(type(f) == 'table' and f or {}) do good = good and (key == 'name' or key == 'access') end
      if not math.tointeger(n) then wrong(('"%s" is not the number of a floor. Line ignored.'):format(tostring(n)))
      else
        if not good then wrong(('floor %d is closed until its line is right, like { name = \'Office\', access = \'admin\' }.'):format(n)) end
        floors[math.tointeger(n)] = good and f
      end
    end
    lifts[#lifts + 1] = { at = at, floors = floors }
  end
end

local function rulesOf(coords)
  local best, far
  for _, e in ipairs(lifts) do
    local d = coords and #(vector2(e.at.x, e.at.y) - vector2(coords.x, coords.y)) or math.huge
    if d <= NEAR and (not far or d < far) then best, far = e, d end
  end
  return best and best.floors
end
local function may(src, floor)
  if floor == false then return false end
  return type(floor) ~= 'table' or floor.access == nil or ZEX.HasAccess(src, floor.access)
end

-- Someone outside who calls it to the floor where they stand: they must be able to leave it.
local function callsFrom(src, e, floor)
  local ped = GetPlayerPed(src)
  if ped == 0 or not e.coords or not e.heights then return false end
  local me, best, far = GetEntityCoords(ped), nil, 1.5
  if #(vector2(me.x, me.y) - vector2(e.coords.x, e.coords.y)) > NEAR then return false end
  for n, h in pairs(e.heights) do
    local d = math.abs(me.z - BODY - h)
    if d < far then best, far = n, d end
  end
  return best == floor
end
-- The one place that refuses. Another script can refuse too: the same event, CancelEvent().
-- inside: are they in the cabin, seen by the server. Not known: nobody gets the exception.
AddEventHandler('sixm:elevatorRequest', function(src, id, wanted, inside)
  if #lifts == 0 then return end
  local floor, e = math.tointeger(tonumber(wanted)), ZexM.GetElevatorState and ZexM.GetElevatorState(id)
  local rules = e and rulesOf(e.coords)
  if e and floor and (not rules or may(src, rules[floor]) or inside == false and callsFrom(src, e, floor)) then return end
  CancelEvent()
  ZEX.Notify(src, ZEX.Text('elevator_refused'), 'error')
end)

-- What a player sees: the names, and what is closed for them.
local function listFor(src)
  local l = {}
  for i, e in ipairs(lifts) do
    local floors = {}
    for n, f in pairs(e.floors) do
      floors[#floors + 1] = { n = n, name = type(f) == 'table' and f.name or type(f) == 'string' and f or nil, closed = not may(src, f) or nil }
    end
    l[i] = { x = e.at.x, y = e.at.y, near = NEAR, floors = floors }
  end
  return l
end
function ZEX.Elevators(src) return listFor(src) end
local function again(src) TriggerClientEvent('zex:elevators', src, listFor(src)) end
for _, name in ipairs({ 'zex:playerLoaded', 'zex:characterSwitched', 'zex:jobChanged', 'zex:groupChanged' }) do
  AddEventHandler(name, function(src) if #lifts > 0 then again(src) end end)
end

ZEX.Command('floor', function(src, args)
  if src == 0 then return ZEX.Answer(src, ZEX.Text('in_game_only'), 'error') end
  TriggerClientEvent('zex:elevatorGo', src, args.floor)
end, { { name = 'floor', type = 'integer', optional = true } })
-- The line to copy into config.lua, for the elevator in front of the one who asks.
ZEX.Command('elevator', function(src)
  if src == 0 then return ZEX.Answer(src, ZEX.Text('in_game_only'), 'error') end
  TriggerClientEvent('zex:elevatorLine', src)
end)
RegisterNetEvent('zex:elevatorLine', function(x, y, z, floors)
  local src = source
  x, y, z, floors = tonumber(x), tonumber(y), tonumber(z), math.tointeger(tonumber(floors))
  if not (x and y and z and floors) or x ~= x or y ~= y or z ~= z or floors < 1 or floors > 200 or not ZEX.MayUse(src, 'elevator') then return end
  local l = {}
  for i = 1, floors do l[i] = ("[%d] = '%s'"):format(i, ZEX.Text('elevator_floor', i)) end
  local line = ('{ at = vector3(%.2f, %.2f, %.2f), floors = { %s } },'):format(x, y, z, table.concat(l, ', '))
  print(line)
  ZEX.AnswerLong(src, line)
end, { debit = 1 })
