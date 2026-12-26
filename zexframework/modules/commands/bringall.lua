-- /bringall: everybody around you, where you stood when you typed it, Config.BringPerSecond at a time.
-- /bringall back: each one where they were. /bringall stop.
-- Never the players of another instance (choosing their character, in a house), nor those whose data is not here yet.
if not ZEX.Module('commands') then return end
local T, answer = ZEX.Text, ZEX.Answer
local going, places = nil, {}   -- going: the one that runs; places: player → where they were
AddEventHandler('playerDropped', function() places[tonumber(source)] = nil end)

ZEX.Command('bringall', function(src, args)
  if src == 0 then return answer(src, T('in_game_only'), 'error') end
  local what = args.action and args.action:lower()
  if what == 'stop' then going = nil return answer(src, T('done'), 'success') end
  if what and what ~= 'back' then return false end
  if going then return answer(src, T('bringall_going'), 'error') end
  local me, h = ZEX.GetPlayerCoords(src)
  if not me then return answer(src, T('no_position'), 'error') end
  local list = {}
  for _, id in ipairs(GetPlayers()) do
    id = tonumber(id)
    if id ~= src and (not what or places[id]) then list[#list + 1] = id end
  end
  local mine, n = {}, 0
  going = mine
  answer(src, T(what and 'bringall_back' or 'bringall_start', #list))
  CreateThread(function()
    for _, id in ipairs(list) do
      if going ~= mine then break end
      local ok, moved = pcall(function()
        local p, turn = ZEX.GetPlayerCoords(id)
        if not (p and DoesPlayerExist(id) and ZEX.GetPlayer(id) and ZEX.SameInstance(src, id)) then return false end
        if what then
          local b = places[id]
          places[id] = nil
          ZEX.Teleport(id, b.x, b.y, b.z, b.h)
        else
          places[id] = places[id] or { x = p.x, y = p.y, z = p.z, h = turn }
          local far, angle = 1.5 + 0.8 * math.sqrt(n), n * 2.39996   -- a spiral: nobody on somebody else
          ZEX.Teleport(id, me.x + far * math.cos(angle), me.y + far * math.sin(angle), me.z + 0.3, h)
        end
        return true
      end)
      if not ok then print('^1/bringall: ' .. tostring(moved) .. '^7') end
      if ok and moved then n = n + 1 Wait(math.floor(1000 / Config.BringPerSecond)) end
    end
    if going == mine then going = nil end
    if DoesPlayerExist(src) then answer(src, T('bringall_done', n), 'success') end
  end)
end, { { name = 'action', optional = true, hint = 'bringall' } })
