-- Doors and garage doors with zex_target: hold Alt, aim at the dot, open or close. The same for everyone: the server decides.
-- Two lines of config.cfg turn it on for the doors of the game: set 6m_garages_alt 1, set 6m_portes_alt 1.
-- The doors of a map added by a resource always open this way: nothing else opens them.
local NEAR, REACH = 8.0, 3.0   -- metres: the dot is there; the choice is there
local spots = {}               -- number of the door → { target, garage, at, door }

local function on(setting) return GetConvarInt(setting, 0) == 1 end
local function isOpen(d) return math.abs(d.angle) > 0.2 end
local function drop(number)
  ZEX.RemoveTarget(spots[number].target)
  spots[number] = nil
end

-- The two halves of a double door move together.
local function move(s, open)
  local l = { { s.door.number, s.door.coords.x, s.door.coords.y, s.door.coords.z } }
  local other = s.door.pair and SixM.GetDoor(s.door.pair)
  if other then l[2] = { other.number, other.coords.x, other.coords.y, other.coords.z } end
  TriggerServerEvent('zex:door', l, open, s.garage, s.at.x, s.at.y, s.at.z)
end
local function add(d)
  local s = { garage = d.garage, at = d.center, door = d }
  local function line(open, text)
    return { text = ZEX.Text(text), icon = 'door', distance = REACH, action = function() move(s, open) end,
      condition = function() return s.door.movable and not s.door.locked and isOpen(s.door) ~= open end }
  end
  s.target = ZEX.AddTarget({ coords = s.at, radius = d.garage and 1.2 or 0.6 },
    { line(true, d.garage and 'garage_open' or 'door_open'), line(false, d.garage and 'garage_close' or 'door_close') })
  spots[d.number] = s
end

if SixM and SixM.GetDoors and SixM.GetDoor then
  CreateThread(function()
    while true do
      local garages, doors, seen = on('6m_garages_alt'), on('6m_portes_alt'), {}
      local maps = SixM.HasMapDoors and SixM.HasMapDoors()
      if (garages or doors or maps) and ZEX.HasTarget() and not IsPedInAnyVehicle(PlayerPedId(), false) then
        for _, d in ipairs(SixM.GetDoors(NEAR) or {}) do
          -- One dot for a double door: the half with the smallest number.
          local wanted = d.garage and garages or not d.garage and (doors or d.map) and not (d.pair and d.pair < d.number)
          if wanted then
            seen[d.number] = true
            if spots[d.number] then spots[d.number].door = d else add(d) end
          end
        end
      end
      for number in pairs(spots) do if not seen[number] then drop(number) end end
      Wait(next(spots) and 500 or 1500)
    end
  end)
end
