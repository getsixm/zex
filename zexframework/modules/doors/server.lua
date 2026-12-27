-- Doors and garage doors opened with Alt (client.lua). ZexM moves them, the same for everyone, also for those who arrive later.
-- A door stays as the last player left it. A door that a script of the server locked stays locked.
local REACH = 6.0          -- metres: from the player to the door. Its place is its hinge, up to 4 metres from the middle of a garage door
local GAP = 3.0            -- metres: nobody else and no vehicle this close to the middle of a garage door that closes
local opened = {}          -- number of the door → its place when it was opened: a garage door that is up has moved

local function on(setting) return GetConvarInt(setting, 0) == 1 end
-- A door of a map added by a resource: its number starts like this. Nothing in the game opens it, so Alt always does.
local function ofMap(doors) return type(doors) == 'table' and type(doors[1]) == 'table' and tostring(doors[1][1]):sub(1, 10) == '0x5a4d4150' end
local function number(v) v = tonumber(v) return v and v == v and math.abs(v) < 100000 and v + 0.0 or nil end

-- Someone else under it: not the one who closes it, they see it.
local function inTheWay(src, at)
  for _, id in ipairs(GetPlayers()) do
    local ped = tonumber(id) ~= src and GetPlayerPed(id) or 0
    if ped ~= 0 and #(GetEntityCoords(ped) - at) < GAP then return true end
  end
  for _, v in ipairs(GetAllVehicles and GetAllVehicles() or {}) do
    if #(GetEntityCoords(v) - at) < GAP then return true end
  end
  return false
end

RegisterNetEvent('zex:door', function(doors, open, garage, mx, my, mz)
  local src = source
  if not on(garage and '6m_garages_alt' or '6m_portes_alt') and not ofMap(doors) or type(doors) ~= 'table' or type(open) ~= 'boolean' or not SixM.SetDoorOpen then return end
  local ped = GetPlayerPed(src)
  if ped == 0 or ZEX.IsDead(src) then return end
  local me = GetEntityCoords(ped)
  mx, my, mz = number(mx), number(my), number(mz)
  local middle = mx and my and mz and vector3(mx, my, mz)
  for i = 1, 2 do
    local d = doors[i]
    if type(d) ~= 'table' then break end
    local id, x, y, z = d[1], number(d[2]), number(d[3]), number(d[4])
    if type(id) ~= 'string' or #id > 20 or not id:match('^0x%x+$') or not (x and y and z) then return end
    -- The place decides, never the number: it is the only thing the server can check.
    local at = not open and opened[id] or vector3(x, y, z)
    if #(at - me) > REACH then return ZEX.Notify(src, ZEX.Text('door_far'), 'error') end
    if SixM.IsDoorLocked(id) or SixM.IsDoorLocked(at) then return ZEX.Notify(src, ZEX.Text('door_locked'), 'error') end
    if not open and garage and inTheWay(src, middle and #(middle - at) < REACH and middle or at) then return ZEX.Notify(src, ZEX.Text('door_in_way'), 'error') end
    local done, why = SixM.SetDoorOpen(at, open, src)
    if not done then return print(('^3zexframework: the door %s did not move: %s^7'):format(id, tostring(why))) end
    opened[id] = open and at or nil
  end
end, { debit = 3 })
