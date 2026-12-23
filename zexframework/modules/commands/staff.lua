-- More commands of the staff, and /help. Nothing here runs at rest.
if not ZEX.Module('commands') then return end
local T = ZEX.Text
local answer, add = ZEX.Answer, ZEX.Command
local TARGET = { name = 'player', type = 'player', act = true, hint = 'player' }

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
  -- A long list: in the chat, it can be read again.
  if src ~= 0 and GetResourceState('chat') == 'started' then return TriggerClientEvent('chat:addMessage', src, { args = { text } }) end
  answer(src, text)
end, { { name = 'command', optional = true, hint = 'command' } })

-- Done by the game of the player, which can be modified: a help for the staff, not a protection.
local frozen, flying = {}, {}
AddEventHandler('playerDropped', function()
  local src = tonumber(source)
  frozen[src], flying[src] = nil, nil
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

-- The server accepts their fast moves as long as it lasts.
add('noclip', function(src)
  if src == 0 then return answer(src, T('in_game_only'), 'error') end
  flying[src] = not flying[src] or nil
  if SixM.SetPlayerAuthority then SixM.SetPlayerAuthority(src, 'all', flying[src] and 0 or 5) end
  TriggerClientEvent('zex:do', src, 'noclip', flying[src] == true)
end)

if ZEX.Module('items') then
  add('clearinventory', function(src, args)
    local p = ZEX.GetPlayer(args.player)
    if not p then return answer(src, T('player_loading'), 'error') end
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
