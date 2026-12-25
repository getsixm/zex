-- Where the player arrives. The server chooses, their game places them.

-- The arrival point, for the other resources: it is written once, in config.lua.
ZEX.Publish('GetStartPoint', function() return ZEX.Copy(Config.Start) end)

if not ZEX.Module('spawn') then return end

local arrivals = {}   -- player id → { at, start, fixed, stop }: their last arrival
AddEventHandler('playerDropped', function() arrivals[tonumber(source)] = nil end)

-- Puts them at the arrival point, even behind the loading screen, and keeps it.
function ZEX.ToStart(src)
  local p, s = ZEX.Copy(Config.Start), ZEX.Players.Session(src)
  if s then
    s.record.position = ZEX.Copy(p)
    ZEX.Saving.Change(s.record)
  end
  SixM.AllowPlayerTeleport(src, p.x, p.y, p.z)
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
  if a.start then return print(('^3%s: no ground at the arrival point (%s). Check Config.Start.^7'):format(who, place)) end
  print(('%s: no ground at their last position (%s), they are put at the arrival point'):format(who, place))
  ZEX.ToStart(src)
end, { debit = 1 })

-- record: nil if the database does not answer.
function ZEX.PlaceArrival(src, record)
  local dead = ZEX.Death.Place(src)   -- they left dead: they come back where they fell
  local last = Config.LastPosition and record and record.position
  local p = dead or ZEX.Place(last) or Config.Start
  -- They left in the air: ZexM looks for the ground below. An older one: the last ground they had, else the arrival point.
  local safe = not dead and last and last.air and (ZEX.Place(last.ground) or Config.Start) or nil
  arrivals[src] = { at = p, start = p == Config.Start }
  local first = not record or record.isNew == true
  -- No character yet: the creation screen has its own camera, the arrival camera would only get in its way.
  local create = not dead and record and record.identity.dateofbirth == '' and ZEX.Provided('Character')
  local to = safe or p
  SixM.AllowPlayerTeleport(src, to.x, to.y, to.z)
  TriggerClientEvent('zex:arrival', src, { x = p.x, y = p.y, z = p.z, h = p.h or 0.0, safe = safe, start = Config.Start, first = first, create = create or nil,
    camera = not dead and not create and (Config.Camera == 'always' or Config.Camera == 'new' and first)
      and { steps = Config.CameraSteps, seconds = Config.CameraSeconds } or nil })
end
