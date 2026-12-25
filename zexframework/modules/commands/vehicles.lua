-- To find a vehicle by the name shown in the game: /car cheetah, /car grotti cheetah. The names: vehicle_names.lua.
local LIST = ZEX.VehicleNames

local function clean(s) return (s:lower():gsub("'%d%d ", ''):gsub('%s+', ' '):gsub('^ ', ''):gsub(' $', '')) end
local shown
local function read()
  if shown then return shown end
  shown = {}
  for spawn, name in LIST:gmatch('(%S+) ([^\n]+)\n') do shown[#shown + 1] = { spawn = spawn, name = clean(name) } end
  return shown
end

-- The name shown of a vehicle, from its name to spawn; that one if it is not in the list. nil: not the name of a vehicle.
function ZEX.VehicleName(spawn)
  spawn = type(spawn) == 'string' and #spawn <= 60 and spawn:lower()
  if not spawn or not spawn:find('^[%w_]+$') or spawn == 'carnotfound' then return nil end
  return ('\n' .. LIST):match('\n' .. spawn .. ' ([^\n]+)') or spawn:sub(1, 1):upper() .. spawn:sub(2):gsub('_', ' ')
end

-- What was typed → the name to spawn, and up to 5 names close to it. When one vehicle alone has exactly this
-- shown name, it is the one. Several, or a part of a name: only the list.
function ZEX.FindVehicle(text)
  local wanted, exact, close, looks = clean(text), {}, {}, {}
  for _, v in ipairs(read()) do
    if v.spawn == wanted then return v.spawn, {} end
    if v.name == wanted or v.name:match('^%S+ (.+)$') == wanted then exact[#exact + 1] = v.spawn end
    if #wanted >= 3 and v.name:find(wanted, 1, true) then
      local l = v.spawn:find('_preset%d*$') and looks or close
      if #l < 5 then l[#l + 1] = v.spawn end
    end
  end
  if #exact == 1 then return exact[1], {} end
  return wanted, #exact > 0 and { table.unpack(exact, 1, 5) } or #close > 0 and close or looks
end
