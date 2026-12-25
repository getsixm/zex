-- /watch 12: the staff watches a player, unseen. /watch again: back where they were, in the instance they were in.
if not ZEX.Module('commands') then return end
local T = ZEX.Text
local answer = ZEX.Answer
local watching = {}    -- id → { who, back = { x, y, z, h, instance } }
local returning = {}   -- id → back: sent back, not there yet

-- An instance made by another script with SixM.CreateInstance: ZEX does not know it. ZexM refuses the one that is closed.
local function toInstance(src, n)
  if ZEX.ToInstance(src, n) then return true end
  if ZEX.IsOurInstance(n) or not SixM.EnterInstance then return false end
  local old = ZEX.GetInstance(src)
  if not SixM.EnterInstance(n, src) then return false end
  if old ~= n then TriggerEvent('zex:instanceChanged', src, n, old) end
  return true
end

-- Seen again once there, 3 s at most: before that, the others would see them on the player they watched.
local function showOnceThere(src, back)
  returning[src] = back
  CreateThread(function()
    local limit = GetGameTimer() + 3000
    repeat
      Wait(100)
      local p = ZEX.GetPlayerCoords(src)
    until not p or #(p - vector3(back.x, back.y, back.z)) < 5.0 or GetGameTimer() > limit
    if returning[src] ~= back then return end   -- gone, or they watch again
    returning[src] = nil
    ZEX.Unseen(src, 'watch', false)
  end)
end

local function stop(src, text)
  local w = watching[src]
  if not w then return end
  watching[src] = nil
  local b = w.back
  TriggerClientEvent('zex:do', src, 'watch', nil, { x = b.x, y = b.y, z = b.z })
  if not toInstance(src, b.instance) then ZEX.LeaveInstance(src) end   -- it was given back
  ZEX.Teleport(src, b.x, b.y, b.z, b.h)
  showOnceThere(src, b)
  answer(src, T(text), 'success')
end

-- Twice a second: where the player is, for a game that does not see them yet. Nothing runs when nobody watches.
local running = false
local function follow()
  if running then return end
  running = true
  CreateThread(function()
    while next(watching) do
      for src, w in pairs(watching) do
        local p = DoesPlayerExist(w.who) and ZEX.GetPlayerCoords(w.who)
        if not DoesPlayerExist(w.who) then stop(src, 'watch_left')
        elseif not ZEX.MayUse(src, 'watch') then stop(src, 'watch_off')   -- their rank or job changed
        elseif p then
          local n = ZEX.GetInstance(w.who) or 0
          if n ~= (ZEX.GetInstance(src) or 0) and not toInstance(src, n) then stop(src, 'watch_off')
          else TriggerClientEvent('zex:do', src, 'watch', w.who, { x = p.x, y = p.y, z = p.z }) end
        end
      end
      Wait(500)
    end
    running = false
  end)
end

ZEX.Command('watch', function(src, args)
  if src == 0 then return answer(src, T('in_game_only'), 'error') end
  local who = args.player
  if not who then
    if not watching[src] then return answer(src, T('watch_who'), 'error') end
    return stop(src, 'watch_off')
  end
  if who == src then return answer(src, T('watch_who'), 'error') end
  local p, h = ZEX.GetPlayerCoords(src)
  if not p or not ZEX.GetPlayerCoords(who) then return answer(src, T('no_position'), 'error') end
  if ZEX.IsDead and ZEX.IsDead(src) then return answer(src, T('watch_dead'), 'error') end
  local w = watching[src]
  watching[src] = { who = who, back = w and w.back or returning[src] or { x = p.x, y = p.y, z = p.z, h = h, instance = ZEX.GetInstance(src) or 0 } }
  returning[src] = nil
  ZEX.Unseen(src, 'watch', true)
  answer(src, T('watch_on', GetPlayerName(who)), 'success')
  follow()
end, { { name = 'player', type = 'player', optional = true, hint = 'player' } })

-- Where they really are, for the database: not above the player they watch.
function ZEX.WatchedFrom(src) return watching[src] and watching[src].back or returning[src] end

AddEventHandler('playerDropped', function()
  local src = tonumber(source)
  watching[src], returning[src] = nil, nil
end)
-- Another character: it starts in the common world.
AddEventHandler('zex:characterLeaving', function(src)
  if watching[src] then watching[src].back.instance = 0 end
  stop(src, 'watch_off')
end)
AddEventHandler('onResourceStop', function(name)
  if name ~= GetCurrentResourceName() then return end
  for src, w in pairs(watching) do
    if not toInstance(src, w.back.instance) then ZEX.LeaveInstance(src) end
    ZEX.Teleport(src, w.back.x, w.back.y, w.back.z, w.back.h)
  end
end)
