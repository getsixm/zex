-- Where the player arrives. The server chooses, their game places them.

-- Config.Starts: one of them at random, never the same twice in a row. Without it: Config.Start.
local last = 0
function ZEX.StartPoint()
  local l = Config.Starts
  if #l == 0 then return ZEX.Copy(Config.Start) end
  local n = #l == 1 and 1 or math.random(#l - 1)
  if #l > 1 and n >= last and last > 0 then n = n + 1 end
  last = n
  return ZEX.Copy(l[n])
end

-- The arrival point, for the other resources: it is written once, in config.lua. With Config.Starts: the closest one to
-- this player, or the first one without a player.
ZEX.Publish('GetStartPoint', function(src)
  local l = Config.Starts
  local best, closest = l[1] or Config.Start, math.huge
  local at = l[2] and src and DoesPlayerExist(src) and ZEX.GetPlayerCoords(src)
  if at then
    for _, p in ipairs(l) do
      local d = #(vector3(p.x, p.y, p.z) - vector3(at.x, at.y, at.z))
      if d < closest then best, closest = p, d end
    end
  end
  return ZEX.Copy(best)
end)

if not ZEX.Module('spawn') then return end

local arrivals = {}   -- player id → { at, start, fixed, stop }: their last arrival
AddEventHandler('playerDropped', function() arrivals[tonumber(source)] = nil end)

-- Puts them at the arrival point, even behind the loading screen, and keeps it.
function ZEX.ToStart(src)
  local p, s = ZEX.StartPoint(), ZEX.Players.Session(src)
  if s then
    s.record.position = ZEX.Copy(p)
    s.fresh, s.solid, s.doubt = nil, nil, nil
    ZEX.Saving.Change(s.record)
    ZEX.Death.Moved(src, p)   -- dead: else they would come back at the bad place the next time
  end
  ZexM.AllowPlayerTeleport(src, p.x, p.y, p.z)
  TriggerClientEvent('zex:arrivalMoved', src, { x = p.x, y = p.y, z = p.z, h = p.h or 0.0 })
end

-- Their game found no ground where they arrive, or they fell. Once for each arrival, until a minute after it.
AddEventHandler('zex:inGame', function()
  local a = arrivals[source]
  if a then a.stop = a.stop or GetGameTimer() + 60000 end
end)
RegisterNetEvent('zex:noGround', function()
  local src = source
  local a = arrivals[src]
  if not a or a.fixed or a.stop and GetGameTimer() > a.stop then return end
  a.fixed = true
  local who, place = ('%s (%d)'):format(GetPlayerName(src), src), ('%.1f, %.1f, %.1f'):format(a.at.x, a.at.y, a.at.z)
  if a.start then
    print(('^3%s: no ground at the arrival point (%s). Check %s.^7'):format(who, place, #Config.Starts > 0 and 'Config.Starts' or 'Config.Start'))
    return #Config.Starts > 1 and ZEX.ToStart(src) or nil
  end
  print(('%s: no ground at their last position (%s), they are put at the arrival point'):format(who, place))
  ZEX.ToStart(src)
end, { debit = 1 })

-- record: nil if the database does not answer.
function ZEX.PlaceArrival(src, record)
  local dead = ZEX.Death.Place(src)   -- they left dead: they come back where they fell
  local last = Config.LastPosition and record and record.position
  local start = ZEX.StartPoint()
  local p = dead or ZEX.Place(last) or start
  -- They left in the air: ZexM looks for the ground below. An older one: the last ground they had, else the arrival point.
  local safe = not dead and last and last.air and (ZEX.Place(last.ground) or start) or nil
  -- Low, and nothing says if it has a ground: a metro, or under the map in an old record. ZexM looks for a ground just
  -- below, and takes the arrival point if there is none. In the world, their game says it (zex:noGround).
  local check = p ~= start and not safe and ZEX.Players.IsLow(p) or nil
  if check then
    local s = ZEX.Players.Session(src)
    if s then s.doubt = true end
    if dead then ZEX.Death.Check(src) end
  end
  arrivals[src] = { at = p, start = p == start }
  local first = not record or record.isNew == true
  -- No character yet: the creation screen has its own camera, the arrival camera would only get in its way.
  local create = not dead and record and record.identity.dateofbirth == '' and ZEX.Provided('Character')
  local to = safe or p
  ZexM.AllowPlayerTeleport(src, to.x, to.y, to.z)
  TriggerClientEvent('zex:arrival', src, { x = p.x, y = p.y, z = p.z, h = p.h or 0.0, safe = safe, check = check, start = start, first = first, create = create or nil,
    camera = not dead and not create and (Config.Camera == 'always' or Config.Camera == 'new' and first)
      and { steps = Config.CameraSteps, seconds = Config.CameraSeconds } or nil })
end
