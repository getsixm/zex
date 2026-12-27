-- The commands of ZEX. Who can do what: config.commands.lua. Here the parameters are already checked:
-- args.player is a player who is here, a number, a rank that exists…
if not ZEX.Module('commands') then return end
local T, R = ZEX.Text, ZEX.Ranks
local answer, add = ZEX.Answer, ZEX.Command

local PLAYER = { name = 'player', type = 'player', hint = 'player' }
local BELOW = { name = 'player', type = 'player', act = true, hint = 'player' }   -- kick: a rank below theirs
local TARGET = { name = 'player', type = 'player', act = 'any', hint = 'player' }
-- Here or away: args.away is then { name, group }, and args.player the identifier of the account.
local WHO = { name = 'player', type = 'who', act = 'any', hint = 'who' }
local TARGET_OR_ME = { name = 'player', type = 'player', act = 'any', optional = true, self = true, hint = 'player_or_me' }

-- The player object, or nil after answering that their data is not here.
local function loaded(src, id)
  local p = ZEX.GetPlayer(id)
  if not p then answer(src, ZEX.NotLoaded(src, id), 'error') end
  return p
end
-- The words of each refusal are in locales: "no_money", "no_weight"…
local function say(src, ok, why, done)
  if ok then answer(src, done, 'success') else answer(src, T('no_' .. tostring(why)), 'error') end
end
-- "Agency, Trainee", or "Unemployed" when the grade has no other name.
local function authorOf(src) return src ~= 0 and ZEX.Players.Identifier(src) or 'console' end
local function jobOf(p) return p.job.gradeLabel ~= p.job.label and ('%s, %s'):format(p.job.label, p.job.gradeLabel) or p.job.label end
-- For the commands that only a player can type.
local function inGame(f)
  return function(src, args)
    if src == 0 then return answer(src, T('in_game_only'), 'error') end
    return f(src, args)
  end
end

-- Players -------------------------------------------------------------------------------------------

add('id', function(src, args)
  local p = loaded(src, args.player)
  if p then answer(src, T('numbers', p.name, p.source, p.characterId)) end
end, { { name = 'player', type = 'player', optional = true, self = true, hint = 'player_or_me' } })

add('players', function(src)
  local l = GetPlayers()
  local lines = { T('player_count', #l) }
  for _, id in ipairs(l) do
    local p = ZEX.GetPlayer(id)
    lines[#lines + 1] = ('%s: %s%s'):format(id, GetPlayerName(id), p and (' (#%d, %s, %s)'):format(p.characterId, p.group, jobOf(p)) or '')
  end
  ZEX.AnswerLong(src, lines)
end)

add('kick', function(src, args)
  local name = GetPlayerName(args.player)
  DropPlayer(args.player, T('kicked') .. (args.reason and '\n' .. T('kick_reason', ZEX.CleanText(args.reason, 200)) or ''))
  answer(src, T('kick_done', name), 'success')
end, { BELOW, { name = 'reason', type = 'text', optional = true, hint = 'optional' } })

add('announce', function(_, args)
  ZEX.Notify(-1, args.text, 'announce', 15, T('announce_title'))
end, { { name = 'text', type = 'text', hint = 'message' } })

-- Ranks ---------------------------------------------------------------------------------------------

add('setgroup', function(src, args)
  local ok, why = R.Give(args.away and args.player or ZEX.Players.Identifier(args.player), args.rank, src)
  say(src, ok, why, T('rank_set', args.away and args.away.name or GetPlayerName(args.player), args.rank))
end, { { name = 'player', type = 'who', hint = 'who' }, { name = 'rank', type = 'rank', hint = 'rank' } })

add('ranks', function(src) answer(src, T('rank_list', table.concat(R.List(), ', '))) end)

add('createrank', function(src, args)
  local ok, r = R.Create(args.name, src)
  say(src, ok, r, T('rank_created', r))
end, { { name = 'name', hint = 'name' } })

add('deleterank', function(src, args)
  local ok, why = R.Delete(args.rank, src)
  say(src, ok, why, T('rank_deleted', args.rank))
end, { { name = 'rank', type = 'rank' } })

-- Reads zex_ranks, zex_jobs, zex_items, zex_bans and the rank of the players here, without restarting.
add('zexreload', function(src)
  local ok = R.Reload() and ZEX.Jobs.Reload() and ZEX.Items.Reload() and ZEX.Bans.Reload()
  if ok then R.Check() end
  say(src, ok, 'database', T('reloaded', #R.List()))
end)

-- Bans ----------------------------------------------------------------------------------------------

if ZEX.Module('bans') then
  local DURATION = { name = 'duration', type = 'duration', hint = 'duration' }
  local REASON = { name = 'reason', type = 'text', hint = 'reason' }
  local function ban(src, license, name, args)
    local ok, r, number = ZEX.Bans.Add(license, args.duration, args.reason, src)
    if ok then return answer(src, T('banned', name, ZEX.Bans.Duration(args.duration), r), 'success') end
    if r == 'banned' then return answer(src, T('already_banned', number), 'error') end
    if r == 'higher' then return answer(src, T('higher', name), 'error') end
    say(src, false, r)
  end

  -- Without act: the bans check the rank themselves, also for a player who is not here.
  add('ban', function(src, args)
    local license = ZEX.Players.Identifier(args.player)
    if not license then return say(src, false, 'left') end
    ban(src, license, GetPlayerName(args.player), args)
  end, { PLAYER, DURATION, REASON })

  add('banoffline', function(src, args) ban(src, args.license, args.license, args) end,
    { { name = 'license', type = 'license', hint = 'license' }, DURATION, REASON })

  add('unban', function(src, args)
    local ok, r = ZEX.Bans.Lift(args.ban, src)
    say(src, ok, r, ok and T('unbanned', r.id, r.name ~= '' and r.name or r.license))
  end, { { name = 'ban', type = 'integer', hint = 'ban' } })

  -- The latest: what fits on the screen of a player, more in the console.
  add('bans', function(src)
    local l = ZEX.Bans.List()
    answer(src, T('ban_count', #l))
    for i = 1, math.min(#l, src == 0 and 20 or 4) do
      local b = l[i]
      answer(src, ('#%d %s, %s: %s'):format(b.id, b.name ~= '' and b.name or b.license, b.ends == 0 and ZEX.Bans.Duration(0) or ZEX.Bans.Date(b.ends), ZEX.CleanText(b.reason, 60)))
    end
  end)
end

-- Money ---------------------------------------------------------------------------------------------

if ZEX.Module('money') then
  add('money', inGame(function(src)
    local p = loaded(src, src)
    if not p then return end
    local l = {}
    for name, balance in pairs(p.getAccounts()) do l[#l + 1] = ('%s: %s'):format(ZEX.AccountLabel(name), ZEX.FormatMoney(balance)) end
    table.sort(l)
    answer(src, table.concat(l, '   '))
  end))

  local parameters = { WHO, { name = 'account', type = 'account', hint = 'account' }, { name = 'amount', type = 'integer', hint = 'amount' } }
  for name, how in pairs({ givemoney = 'add', removemoney = 'remove', setmoney = 'set' }) do
    add(name, function(src, args)
      if not args.away and not loaded(src, args.player) then return end
      local who = args.away and args.player or ZEX.Players.Identifier(args.player)
      local ok, r = ZEX.ChangeMoneyByIdentifier(who, how, args.account, args.amount, ('/%s %s'):format(name, authorOf(src)))
      say(src, ok, r, ok and T('money_set', args.away and args.away.name or GetPlayerName(args.player), ZEX.FormatMoney(r), ZEX.AccountLabel(args.account)))
    end, parameters)
  end
end

-- Jobs ----------------------------------------------------------------------------------------------

if ZEX.Module('jobs') then
  add('setjob', function(src, args)
    if args.away then
      local ok, why = ZEX.Jobs.Give(args.player, args.job, args.grade, authorOf(src))
      return say(src, ok, why, ok and T('job_set', args.away.name, jobOf({ job = ZEX.Jobs.Describe({ name = args.job, grade = args.grade or 0 }) })))
    end
    local p = loaded(src, args.player)
    if not p then return end
    local ok, why = p.setJob(args.job, args.grade or 0)
    say(src, ok, why, T('job_set', p.name, jobOf(p)))
  end, { WHO, { name = 'job', type = 'job', hint = 'job' }, { name = 'grade', type = 'integer', optional = true, hint = 'grade' } })

  add('job', inGame(function(src)
    local p = loaded(src, src)
    if p then answer(src, jobOf(p)) end
  end))
end

-- Items ---------------------------------------------------------------------------------------------

if ZEX.Module('items') then
  for name, method in pairs({ giveitem = 'addItem', removeitem = 'removeItem' }) do
    add(name, function(src, args)
      local p = loaded(src, args.player)
      if not p then return end
      local ok, why = p[method](args.item, args.count or 1)
      if ok and name == 'giveitem' then TriggerEvent('zex:itemByCommand', p.source, args.item, args.count or 1) end
      say(src, ok, why, T('item_set', p.name, p.getItemCount(args.item), ZEX.Items.list[args.item].label))
    end, { TARGET, { name = 'item', type = 'item', hint = 'item' }, { name = 'count', type = 'integer', optional = true, hint = 'count' } })
  end

  add('items', inGame(function(src)
    local p = loaded(src, src)
    if not p then return end
    local l = {}
    for _, o in ipairs(p.getInventory()) do l[#l + 1] = ('%d × %s'):format(o.count, o.label) end
    answer(src, T('item_list', ZEX.Decimal(p.getWeight() / 1000), ZEX.Decimal(p.getMaxWeight() / 1000), #l > 0 and table.concat(l, ', ') or T('nothing')))
  end))
end

-- Health --------------------------------------------------------------------------------------------

add('revive', function(src, args)
  local ok, why = ZEX.Revive(args.player)
  say(src, ok, why, T('revived', GetPlayerName(args.player)))
end, { TARGET_OR_ME })

add('heal', function(src, args)
  if ZexM.AllowHealing then ZexM.AllowHealing(args.player, 10) end   -- their game heals them: not a cheat
  if not ZEX.Revive(args.player) then TriggerClientEvent('zex:do', args.player, 'heal') end
  if ZEX.FillStatuses then ZEX.FillStatuses(args.player) end
  answer(src, T('healed', GetPlayerName(args.player)), 'success')
end, { TARGET_OR_ME })

-- Moving --------------------------------------------------------------------------------------------

add('coords', inGame(function(src)
  local p, h = ZEX.GetPlayerCoords(src)
  if not p then return answer(src, T('no_position'), 'error') end
  local text = ('x = %.2f, y = %.2f, z = %.2f, h = %.1f'):format(p.x, p.y, p.z, h)
  answer(src, text)
  print(('%s: { %s }'):format(GetPlayerName(src), text))
end))

-- Where they were before the last move made by a command, and in which instance.
local before = {}
local function remember(src)
  local p, h = ZEX.GetPlayerCoords(src)
  if p then before[src] = { x = p.x, y = p.y, z = p.z, h = h, instance = ZEX.GetInstance(src) or 0 } end
end
AddEventHandler('playerDropped', function() before[tonumber(source)] = nil end)

add('return', function(src, args)
  local to = before[args.player]
  if not to then return answer(src, T('no_return'), 'error') end
  remember(args.player)
  if not ZEX.ToInstance(args.player, to.instance) then ZEX.LeaveInstance(args.player) end   -- it was given back
  ZEX.Teleport(args.player, to.x, to.y, to.z, to.h)
end, { TARGET_OR_ME })

add('tp', inGame(function(src, args)
  if math.abs(args.x) > 100000 or math.abs(args.y) > 100000 or math.abs(args.z) > 10000 then return false end
  remember(src)
  ZEX.Teleport(src, args.x, args.y, args.z, args.heading)
end), { { name = 'x', type = 'number' }, { name = 'y', type = 'number' }, { name = 'z', type = 'number' },
  { name = 'heading', type = 'number', optional = true, hint = 'optional' } })

local function place(src, who, near)
  local p, h = ZEX.GetPlayerCoords(near)
  if not p then return answer(src, T('no_position'), 'error') end
  remember(who)
  ZEX.ToInstance(who, ZEX.GetInstance(near) or 0)   -- else they would not see each other
  ZEX.Teleport(who, p.x + 1.0, p.y, p.z, h)
end
add('goto', inGame(function(src, args) place(src, src, args.player) end), { PLAYER })
add('bring', inGame(function(src, args) place(src, args.player, src) end), { TARGET })

-- /instance: yours. /instance 12: theirs. /instance 12 5: puts them in the instance 5. 0: the common world.
add('instance', function(src, args)
  local id, n = args.player, args.instance
  if n then
    local ok, why = ZEX.ToInstance(id, n)
    if not ok then return answer(src, why == 'unavailable' and ZEX.PickText('zex_inventory', nil, 'unavailable') or T('no_' .. why), 'error') end
  end
  local now = ZEX.GetInstance(id) or 0
  answer(src, T(now == 0 and 'instance_common' or 'instance_in', GetPlayerName(id), now), n and 'success' or nil)
end, { TARGET_OR_ME, { name = 'instance', type = 'integer', optional = true, hint = 'instance' } })

-- Back to the arrival point, here or away, by the number of the character: for who cannot join any more.
add('unstuck', function(src, args)
  local Players, Database, S = ZEX.Players, ZEX.Database, ZEX.Saving
  local id = math.tointeger(tonumber(args.character:match('^#?(%d+)$')))
  if not id then return false end
  local l = Database.Read([[SELECT c.identifier, c.death, u.name, u.user_group, u.last_character FROM zex_characters c
    JOIN zex_users u ON u.identifier = c.identifier WHERE c.id = ?]], { id })
  local c = l and l[1]
  if not c then return answer(src, T(l and 'no_account' or 'no_database'), 'error') end
  if Config.StrictRanks and not R.CanActOnAccount(src, c.identifier, c.user_group) then return answer(src, T('higher', c.name), 'error') end
  local start, ok = ZEX.StartPoint(), nil
  local function move(death)   -- who left dead comes back where they fell
    if type(death) == 'table' then death.x, death.y, death.z, death.h = start.x, start.y, start.z, start.h end
    return death
  end
  local r = Players.Record(c.identifier)
  if not r and (c.last_character == id or c.last_character == 0) then r = Players.Fetch(c.identifier) end
  if r and r.id == id then
    local here = r.session and r.session.src
    if here and Players.inGame[here] then
      remember(here)
      ZEX.LeaveInstance(here)
      ZEX.Teleport(here, start.x, start.y, start.z, start.h)
      ZEX.Death.Moved(here, start)
      ok = true
    elseif here and ZEX.ToStart then
      ZEX.LeaveInstance(here)
      ZEX.ToStart(here)
      ok = true
    else
      r.position = start
      move(r.death)
      S.Change(r)
      ok = S.WriteNow(r)
    end
  else   -- not the one they play
    if r then S.Forget(r) end
    local death = move(ZEX.ReadJson(c.death))
    ok = Database.Update('UPDATE zex_characters SET position = ?, death = ? WHERE id = ?', { json.encode(start), death and json.encode(death) or '', id })
  end
  answer(src, T(ok and 'done' or 'no_database'), ok and 'success' or 'error')
end, { { name = 'character', hint = 'character' } })

-- Done by the game of the player --------------------------------------------------------------------

add('tpm', inGame(function(src)
  remember(src)
  if ZexM.SetPlayerAuthority then ZexM.SetPlayerAuthority(src, 'teleport', 15) end   -- their game does the move
  TriggerClientEvent('zex:do', src, 'tpm')
end))
-- The server holds it, so that it ends at once with the rank, the job or the character that opened it.
local gods = {}
local function god(src, yes)
  gods[src] = yes or nil
  TriggerClientEvent('zex:do', src, 'god', yes)
end
add('god', inGame(function(src) god(src, not gods[src]) end))
AddEventHandler('playerDropped', function() gods[tonumber(source)] = nil end)
for _, e in ipairs({ 'zex:groupChanged', 'zex:jobChanged', 'zex:characterSwitched' }) do
  AddEventHandler(e, function(src) if gods[src] and not ZEX.MayUse(src, 'god') then god(src, false) end end)
end
-- Their game says which vehicle; the server deletes it for everyone, even when it belongs to another player.
local FAR = 60.0       -- metres: a long plane, a driver still rolling
-- The server looks itself. A vehicle, of the same world, close to them, and still their right.
local function mayDelete(src, id)
  local at, known = ZEX.GetPlayerCoords(src), false
  for _, v in ipairs(GetAllVehicles()) do if v == id then known = true break end end
  if not known or not at or not ZEX.MayUse(src, 'dv') or not ZEX.SameInstanceAsVehicle(src, id) then return false end
  local p = GetEntityCoords(id)
  return #(vector3(p.x, p.y, p.z) - vector3(at.x, at.y, at.z)) <= FAR
end
local deleting = {}   -- source → until when their game can answer, one time for each /dv
add('dv', inGame(function(src, args)
  if args.zone then   -- all those around: the right of /dvall too
    local radius = tonumber(args.zone)
    if not radius or not (radius > 0) then return false end
    if not ZEX.MayUse(src, 'dvall') then return answer(src, T('refused'), 'error') end
    return ZEX.ClearVehicles(src, 'around', radius)
  end
  local l = deleting[src] or {}
  deleting[src] = l
  l[#l + 1] = GetGameTimer() + 5000
  TriggerClientEvent('zex:do', src, 'dv')
end), { { name = 'zone', optional = true, hint = 'dv' } })
RegisterNetEvent('zex:dv', function(id)
  local src = source
  local l, stop = deleting[src] or {}, nil
  repeat stop = table.remove(l, 1) until not stop or GetGameTimer() <= stop
  id = math.tointeger(id)
  if not stop or not id then return end
  if not mayDelete(src, id) then
    TriggerClientEvent('zex:do', src, 'dvKept', id)
    return answer(src, T('dvall_done', 0), 'error')
  end
  if not ZexM.DeleteNetworkEntity(id) then return TriggerClientEvent('zex:do', src, 'dvHere', id) end   -- an older ZexM
  TriggerClientEvent('zex:do', src, 'dvDone', id)
end, { debit = 10 })   -- as many as the commands a player can write: 2 kept half of the vehicles there
AddEventHandler('playerDropped', function() deleting[source] = nil end)
add('fix', inGame(function(src)
  TriggerClientEvent('zex:do', src, 'fix')
  local id = ZEX.VehicleOf(src)
  if id then ZEX.RepairVehicle(id) end   -- for everyone, and its engine
end))
add('car', inGame(function(src, args)
  local name, first = ZEX.FindVehicle(args.model)
  if ZEX.IsVehicleBanned and ZEX.IsVehicleBanned(name) then return answer(src, T('vehicle_banned'), 'error') end
  -- Their game makes it: the server says yes to this one vehicle, even with 6m_creation_stricte. A ready look can be any vehicle.
  if ZexM.AllowCreation then ZexM.AllowCreation(src, not tostring(name):find('_preset%d*$') and name or nil, 1, 20) end
  TriggerClientEvent('zex:do', src, 'car', name, first)
end), { { name = 'model', type = 'text', hint = 'model' } })

-- World ---------------------------------------------------------------------------------------------

add('time', function(src, args)
  local h, m = args.time:match('^(%d%d?)[ :h]*(%d?%d?)$')
  h, m = tonumber(h), tonumber(m) or 0
  if not h then return false end
  if h > 23 or m > 59 then return answer(src, T('wrong_time'), 'error') end
  ZexM.SetWorldTime(h, m)
  answer(src, T('done'), 'success')
end, { { name = 'time', type = 'text', hint = 'time' } })
