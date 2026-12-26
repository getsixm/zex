-- More commands of the staff, and /help. Nothing here runs at rest.
if not ZEX.Module('commands') then return end
local T = ZEX.Text
local answer, add = ZEX.Answer, ZEX.Command
local TARGET = { name = 'player', type = 'player', act = 'any', hint = 'player' }

-- /help: the commands this player can use. /help car: how to write it.
add('help', function(src, args)
  local l = ZEX.CommandsOf(src)
  if args.command then
    local wanted = args.command:gsub('^/', ''):lower()
    for _, c in ipairs(l) do
      if c.name == wanted then return answer(src, c.help ~= '' and ('%s: %s'):format(c.usage, c.help) or c.usage) end
    end
    return answer(src, T('refused'), 'error')
  end
  local names = {}
  for i, c in ipairs(l) do names[i] = '/' .. c.name end
  local text = T('your_commands', table.concat(names, '  '))
  ZEX.AnswerLong(src, text)
end, { { name = 'command', optional = true, hint = 'command' } })

-- Done by the game of the player, which can be modified: a help for the staff, not a protection.
local frozen, flying = {}, {}

-- Unseen by the others, and free to go anywhere: /noclip and /watch, each with its own reason. It ends with the last one.
local unseen = {}   -- id → { reason = true }
function ZEX.Unseen(src, reason, yes)
  local l = unseen[src] or {}
  l[reason] = yes or nil
  unseen[src] = next(l) and l or nil
  if SixM.SetPlayerAuthority then SixM.SetPlayerAuthority(src, 'all', unseen[src] and 0 or 5) end
  if SixM.HidePlayer then SixM.HidePlayer(src, unseen[src] ~= nil) end   -- a ZexM without it: only their own game hides them
end
function ZEX.HasUnseen(src) return unseen[src] ~= nil end
AddEventHandler('playerDropped', function()
  local src = tonumber(source)
  frozen[src], flying[src], unseen[src] = nil, nil, nil
end)

-- ZEX stops: nobody flies nor hides any more, the server trusts no fast move.
AddEventHandler('onResourceStop', function(name)
  if name ~= GetCurrentResourceName() then return end
  local l = unseen
  unseen = {}
  for src, reasons in pairs(l) do for reason in pairs(reasons) do ZEX.Unseen(src, reason, false) end end
end)

add('freeze', function(src, args)
  local id = args.player
  frozen[id] = not frozen[id] or nil
  TriggerClientEvent('zex:do', id, 'freeze', frozen[id] == true)
  answer(src, T(frozen[id] and 'freeze_on' or 'freeze_off', GetPlayerName(id)), 'success')
end, { TARGET })

add('kill', function(src, args)
  TriggerClientEvent('zex:do', args.player, 'kill')
  answer(src, T('done'), 'success')
end, { TARGET })

local function fly(src, yes)
  flying[src] = yes or nil
  ZEX.Unseen(src, 'noclip', flying[src])
  TriggerClientEvent('zex:do', src, 'noclip', flying[src] == true)
end
add('noclip', function(src)
  if src == 0 then return answer(src, T('in_game_only'), 'error') end
  fly(src, not flying[src])
end)
-- Their rank, their job or their character changed.
for _, e in ipairs({ 'zex:groupChanged', 'zex:jobChanged', 'zex:characterSwitched' }) do
  AddEventHandler(e, function(src) if flying[src] and not ZEX.MayUse(src, 'noclip') then fly(src, false) end end)
end

if ZEX.Module('items') then
  add('clearinventory', function(src, args)
    local p = ZEX.GetPlayer(args.player)
    if not p then return answer(src, ZEX.NotLoaded(src, args.player), 'error') end
    for _, item in ipairs(p.getInventory()) do
      if not Config.Accounts[item.name] then p.removeItem(item.name, item.count, item.slot) end   -- money as an item stays
    end
    answer(src, T('done'), 'success')
  end, { TARGET })
end

add('clearall', function(src)
  TriggerClientEvent('chat:clear', -1)
  answer(src, T('done'), 'success')
end)

add('weather', function(src, args)
  if SixM.SetWorldWeather(args.weather, Config.WeatherSeconds) == false then return answer(src, ZEX.PickText('zex_inventory', nil, 'unavailable'), 'error') end
  answer(src, T('done'), 'success')
end, { { name = 'weather', type = 'weather', help = table.concat(ZEX.Sorted(Config.Weathers), ', ') } })
