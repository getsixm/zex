-- The vehicles that belong to a character (table zex_vehicles). Only the data: a garage, a shop or a
-- key resource reads and changes it with these functions. Call them in a thread (they wait for the database).
--
--   ZEX.AddOwnedVehicle(id, model, plate, props, network)   true, plate (a free plate is made if plate is nil)
--   ZEX.LinkVehicle(plate, network)                 this vehicle of the world is that one: at each time it comes out.
--                                                   Its trunk, its glovebox and its keys are then the same as before
--   ZEX.GetOwnedVehicles(id)                        { { plate, model, props, stored, key } }
--   ZEX.GetVehicleOwner(plate)                      characterId, id (nil if the owner is not here)
--   ZEX.SetVehicleProps(plate, props)               ZEX.SetVehicleStored(plate, stored)
--   ZEX.TransferVehicle(plate, id)                  ZEX.RemoveOwnedVehicle(plate)
-- A refusal is false and why: 'left', 'model', 'plate', 'taken', 'props', 'vehicle', 'database', 'disabled',
-- 'world' (no such vehicle in the world), 'out' (already in the world).
--   zex:vehicleOwnerChanged (plate, characterId, oldCharacterId): nil when added or removed
local Players, Database = ZEX.Players, ZEX.Database
local LETTERS = 'ABCDEFGHJKLMNPRSTUVWXYZ0123456789'

if not ZEX.Module('vehicles') then
  local function off() return false, 'disabled' end
  for _, name in ipairs({ 'AddOwnedVehicle', 'LinkVehicle', 'SetVehicleProps', 'SetVehicleStored', 'TransferVehicle', 'RemoveOwnedVehicle' }) do ZEX.Publish(name, off) end
  ZEX.Publish('GetOwnedVehicles', function() return {} end)
  ZEX.Publish('GetVehicleOwner', function() return nil end)
  return
end

-- A plate: 1 to 8 capital letters, digits or spaces inside, as the game shows it.
local function plateOf(p)
  if type(p) ~= 'string' then return nil end
  p = p:upper():gsub('^%s+', ''):gsub('%s+$', '')
  return p ~= '' and #p <= 8 and not p:find('[^A-Z0-9 ]') and p or nil
end
local function propsOf(props)
  if props == nil then return '{}' end
  if type(props) ~= 'table' then return nil end
  local ok, text = pcall(json.encode, props)
  return ok and #text <= 60000 and text or nil
end
local function character(id)
  local s = Players.Session(id)
  return s and s.record and s.record.id, s
end
local function read(plate)
  local l = Database.Read('SELECT plate, character_id, model, props, stored, vehicle_key FROM zex_vehicles WHERE plate = ?', { plate })
  if not l then return nil, 'database' end
  if not l[1] then return nil, 'vehicle' end
  return l[1]
end
local taking = {}   -- plate → true: being registered
local function freePlate()
  for _ = 1, 50 do
    local p = {}
    for i = 1, 8 do local n = math.random(#LETTERS) p[i] = LETTERS:sub(n, n) end
    p = table.concat(p)
    local l = Database.Read('SELECT 1 FROM zex_vehicles WHERE plate = ?', { p })
    if l and not l[1] then return p end
  end
end

-- The key ZexM gives to a vehicle of the world is new each time it is created. The first one is kept, then given back.
local link
function link(plate, network)
  plate = plateOf(plate)
  if not plate then return false, 'plate' end
  local v = math.type(network) == 'integer' and ZexM and ZexM.GetNetworkVehicle and ZexM.GetNetworkVehicle(network)
  if not v or not v.key then return false, 'world' end
  local row, why = read(plate)
  if not row then return false, why end
  local kept = row.vehicle_key
  if kept == v.key then return true end
  if (kept or '') == '' then
    local n = Database.Update("UPDATE zex_vehicles SET vehicle_key = ? WHERE plate = ? AND vehicle_key = ''", { v.key, plate })
    if not n then return false, 'database' end
    if n == 0 then return link(plate, network) end   -- another request was first: its key counts
    return true
  end
  if not ZexM.SetVehicleKey or not ZexM.SetVehicleKey(network, kept) then return false, 'out' end
  return true
end
ZEX.Publish('LinkVehicle', link)

ZEX.Publish('AddOwnedVehicle', function(id, model, plate, props, network)
  local who, s = character(id)
  if not who then return false, 'left' end
  if type(model) ~= 'string' or model == '' or #model > 64 then return false, 'model' end
  local text = propsOf(props)
  if not text then return false, 'props' end
  if plate == nil then plate = freePlate() else plate = plateOf(plate) end
  if not plate then return false, 'plate' end
  if taking[plate] then return false, 'taken' end
  taking[plate] = true
  local row, no = read(plate)
  if row or no == 'database' then taking[plate] = nil return false, row and 'taken' or no end
  if character(id) ~= who then taking[plate] = nil return false, 'left' end
  -- In the same writing as the character: the money a shop has just taken and the vehicle, both or none.
  ZEX.Saving.Also(s.record, 'INSERT IGNORE INTO zex_vehicles (plate, character_id, model, props, stored, created_at) VALUES (?, ?, ?, ?, 1, ?)',
    { plate, who, model, text, os.time() })
  if ZEX.Saving.WriteNow(s.record) then taking[plate] = nil end   -- else it stays taken: it is written when the database answers
  if network ~= nil then
    local ok, why = link(plate, network)
    if not ok then print(('^3AddOwnedVehicle: %s is registered, but not linked to the vehicle %s (%s)^7'):format(plate, tostring(network), why)) end
  end
  TriggerEvent('zex:vehicleOwnerChanged', plate, who, nil)
  return true, plate
end)

ZEX.Publish('GetOwnedVehicles', function(id)
  local who = character(id)
  local l = who and Database.Read('SELECT plate, model, props, stored, vehicle_key FROM zex_vehicles WHERE character_id = ? ORDER BY created_at, plate', { who }) or {}
  for i, v in ipairs(l) do
    local ok, props = pcall(json.decode, v.props or '{}')
    l[i] = { plate = v.plate, model = v.model, props = ok and props or {}, stored = v.stored == 1, key = v.vehicle_key ~= '' and v.vehicle_key or nil }
  end
  return l
end)

ZEX.Publish('GetVehicleOwner', function(plate)
  local v = plateOf(plate) and read(plateOf(plate))
  if not v then return nil end
  for _, s in ipairs(Players.Sessions()) do
    if s.record.id == v.character_id then return v.character_id, s.src end
  end
  return v.character_id
end)

local function update(plate, query, values)
  plate = plateOf(plate)
  if not plate then return false, 'plate' end
  values[#values + 1] = plate
  local n = Database.Update(query, values)
  if not n then return false, 'database' end
  if n == 0 then
    local _, why = read(plate)
    if why then return false, why end
  end
  return true
end

ZEX.Publish('SetVehicleProps', function(plate, props)
  local text = propsOf(props)
  if not text then return false, 'props' end
  return update(plate, 'UPDATE zex_vehicles SET props = ? WHERE plate = ?', { text })
end)
ZEX.Publish('SetVehicleStored', function(plate, stored)
  return update(plate, 'UPDATE zex_vehicles SET stored = ? WHERE plate = ?', { stored and 1 or 0 })
end)

ZEX.Publish('TransferVehicle', function(plate, id)
  local who = character(id)
  if not who then return false, 'left' end
  plate = plateOf(plate)
  if not plate then return false, 'plate' end
  local v, why = read(plate)
  if not v then return false, why end
  local ok, err = update(plate, 'UPDATE zex_vehicles SET character_id = ? WHERE plate = ?', { who })
  if not ok then return false, err end
  TriggerEvent('zex:vehicleOwnerChanged', plate, who, v.character_id)
  return true
end)

ZEX.Publish('RemoveOwnedVehicle', function(plate)
  plate = plateOf(plate)
  if not plate then return false, 'plate' end
  local v, why = read(plate)
  if not v then return false, why end
  if not Database.Update('DELETE FROM zex_vehicles WHERE plate = ?', { plate }) then return false, 'database' end
  TriggerEvent('zex:vehicleOwnerChanged', plate, nil, v.character_id)
  return true
end)
