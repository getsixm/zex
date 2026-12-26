-- The commands, those of ZEX and those of other resources. The chat, the console of the player and the
-- console of the server all go through `run`: the same check, the same history.
--
--   ZEX.RegisterCommand('cuff', { 'admin', { job = 'police', grade = 1 } }, function(source, args)
--     …
--   end, 'Cuff a player', { { name = 'player', type = 'player' } })
--
-- The line of config.commands.lua, if there is one, comes before the access given by the script, and can
-- give the command another name. The name the script gives is its key: it never changes.
-- The parameters are checked before the function, which receives them by number and by name
-- (args[1], args.player). Types: player, integer, number, word, text (the rest of the line), rank, job,
-- item, account, duration, license, weather, who (a player, or the identifier of an account that is away). optional = true: can be missing. act = true (staff): only a player whose rank is lower. act = 'any':
-- any player, except with Config.StrictRanks. label: the word shown instead of the name. Returning false: the command was not written well.
local Players, R, H, T = ZEX.Players, ZEX.Ranks, ZEX.History, ZEX.Text
local commands = {}   -- typed name → { key, name, access, f, help, parameters, resource }
local refused = {}    -- keys whose name is already taken: said once, at that moment
local FILE = ZEX.CommandsFile

-- The lines of config.commands.lua, by key in small letters: { name, access }, or false (closed).
-- Also accepted: an access alone, as before (kick = { 'admin' }).
local C = {}
local FIELDS = { enabled = true, name = true, access = true }
local function read(key, v)
  if type(v) ~= 'table' or v.enabled == nil and v.name == nil and v.access == nil then return v ~= false and { access = v } end
  local function wrong(text) ZEX.SayMistake(FILE, { key }, ('"%s": %s This command is closed.'):format(key, text)) return false end
  for field in pairs(v) do
    if not FIELDS[field] then return wrong(('"%s" does not exist here.%s'):format(tostring(field), ZEX.Closest(field, FIELDS))) end
  end
  if v.enabled ~= nil and type(v.enabled) ~= 'boolean' then return wrong('enabled must be true or false, without quotes.') end
  if v.enabled == false then return false end
  local name = v.name == nil and key or v.name
  if type(name) ~= 'string' or not name:match('^/?[%w_%-]+$') or #name > 32 then return wrong('name must be one word between quotes, without accents.') end
  return { name = name:gsub('^/', ''):lower(), access = v.access }
end
for key, v in pairs(Config.Commands) do C[tostring(key):lower()] = read(tostring(key), v) end

-- What players type for this command of ZEX, or nil if it is off.
function ZEX.CommandName(key)
  for name, c in pairs(commands) do if c.key == key then return name end end
end
-- May this player use the command of this key now?
function ZEX.MayUse(src, key)
  for _, c in pairs(commands) do if c.key == key then return ZEX.HasAccess(src, c.access) end end
  return false
end
-- The same for another resource (chat: the staff). A command that is off still says who the staff is.
ZEX.Publish('CanUseCommand', function(src, key)
  local c = type(key) == 'string' and C[key]
  return type(c) == 'table' and c.access ~= nil and ZEX.HasAccess(src, c.access)
end)
-- A text that names commands (« /bills »): with the names of this server.
function ZEX.WithCommandNames(text)
  return (text:gsub('/(%l+)', function(key) return C[key] and C[key].name and '/' .. C[key].name or nil end))
end

-- Answers the player, or in the console.
function ZEX.Answer(src, text, kind)
  if src == 0 then print(text) else ZEX.Notify(src, text, kind) end
end
-- A long text, or a list of lines: in the chat, where it can be read again. Without a chat, one notification per line.
function ZEX.AnswerLong(src, lines)
  lines = type(lines) == 'table' and lines or { lines }
  local chat = src ~= 0 and GetResourceState('chat') == 'started' and GetConvar('chat_enabled', '1') ~= '0'
  for _, l in ipairs(lines) do
    if chat then TriggerClientEvent('chat:addMessage', src, { args = { l } }) else ZEX.Answer(src, l) end
  end
end
local answer = ZEX.Answer

-- The commands this player can use: { { name, usage, help } }, sorted.
function ZEX.CommandsOf(src)
  local l = {}
  for _, c in pairs(commands) do
    if ZEX.HasAccess(src, c.access) then l[#l + 1] = { name = c.name, usage = ZEX.Usage(c), help = c.help } end
  end
  table.sort(l, function(a, b) return a.name < b.name end)
  return l
end

-- What the player sees in their chat. It is only a display: the right is checked at each request.
function ZEX.SendCommands(src)
  local l = {}
  for _, c in pairs(commands) do
    local parameters = {}
    for i, p in ipairs(c.parameters) do parameters[i] = { name = p.label or p.name, help = p.help or '' } end
    l[#l + 1] = { name = '/' .. c.name, help = c.help, parameters = parameters, allowed = ZEX.HasAccess(src, c.access) }
  end
  TriggerClientEvent('zex:commands', src, l)
end
local planned = false
local function sendAgain()
  if planned then return end
  planned = true
  SetTimeout(500, function()
    planned = false
    for _, s in ipairs(Players.Sessions()) do ZEX.SendCommands(s.src) end
  end)
end

-- The parameters ------------------------------------------------------------------------------------

local types = {}
function types.word(word) return word end
types.text = types.word
function types.integer(word)
  local n = math.tointeger(tonumber(word))
  if not n or math.abs(n) > 9000000000000000 then return nil, T('not_a_whole_number', word) end
  return n
end
function types.number(word)
  local n = tonumber((word:gsub(',', '.')))
  if not n or n ~= n or math.abs(n) == math.huge then return nil, T('not_a_number', word) end
  return n
end
function types.rank(word)
  if R.Exists(word) then return word end
  return nil, T('unknown_rank', word, table.concat(R.List(), ', '))
end
function types.job(word)
  if ZEX.Jobs.Exists(word) then return word end
  return nil, T('unknown_job', word)
end
function types.item(word)
  local name, near = ZEX.Items.Find(word)
  if name then return name end
  if #near > 0 then return nil, T('unknown_item_near', word, table.concat(near, ', ')) end
  return nil, T('unknown_item', word)
end
function types.account(word)
  if Config.Accounts[word] then return word end
  return nil, T('unknown_account', word)
end
function types.duration(word)
  local seconds = ZEX.Bans.Seconds(word)
  if not seconds then return nil, T('wrong_duration', word) end
  return seconds
end
function types.license(word)
  if word:match('^license:%w+$') then return word end
  return nil, T('wrong_license', word)
end
-- 12: the player number 12. #45: the character number 45. me: yourself.
function types.player(word, src)
  if word == 'me' or word == T('me') then
    if src == 0 then return nil, T('in_game_only') end
    return src
  end
  local character = word:match('^#(%d+)$')
  if character then
    local p = ZEX.GetPlayerByCharacterId(math.tointeger(tonumber(character)))
    if p then return p.source end
  end
  local id = word:match('^%d+$') and math.tointeger(tonumber(word))
  if id and DoesPlayerExist(id) then return id end
  return nil, T('player_not_found', word)
end
ZEX.ReadPlayer = types.player
-- A player who is here: their number. Else the account, by license or #character: its identifier, then { name, group }.
function types.who(word, src)
  local id, why = types.player(word, src)
  if id then return id end
  local character = word:match('^#(%d+)$')
  if not character and not word:match('^license:[%w_]+$') then return nil, why end
  local l
  if character then
    character = math.tointeger(tonumber(character)) or 0
    l = ZEX.Database.Read([[SELECT u.identifier, u.name, u.user_group, u.last_character FROM zex_characters c
      JOIN zex_users u ON u.identifier = c.identifier WHERE c.id = ?]], { character })
  else
    l = ZEX.Database.Read('SELECT identifier, name, user_group FROM zex_users WHERE identifier = ?', { word })
  end
  if not l then return nil, T('no_database') end
  local u = l[1]
  -- Only the character they play: the change would go to that one.
  if not u or character and u.last_character ~= 0 and u.last_character ~= character then return nil, T('no_account') end
  local here = ZEX.GetPlayerByIdentifier(u.identifier)
  if here then
    if character then return nil, T('no_account') end   -- here, with another character
    return here.source
  end
  return u.identifier, nil, { name = u.name, group = u.user_group }
end
function types.weather(word)
  local name = Config.Weathers[word:lower()]
  if name then return name end
  return nil, T('unknown_weather', table.concat(ZEX.Sorted(Config.Weathers), ', '))
end

function ZEX.Usage(c)
  local words = { '/' .. c.name }
  for _, p in ipairs(c.parameters) do words[#words + 1] = (p.optional and '[%s]' or '<%s>'):format(p.label or p.name) end
  return table.concat(words, ' ')
end
local function usage(c) return T('usage', ZEX.Usage(c)) end

local function rankCounts(p) return p.act and (p.act ~= 'any' or Config.StrictRanks) end

-- Returns the values, or nil and the text to answer. target: the first player aimed at.
local function check(c, src, words)
  local args, target = {}, nil
  for i, p in ipairs(c.parameters) do
    local word = words[i]
    if p.type == 'text' and word then word = table.concat(words, ' ', i) end
    if word == nil or word == '' then
      if not p.optional then return nil, usage(c) end
      if p.type == 'player' and p.self then
        if src == 0 then return nil, T('in_game_only') end
        args[i] = src
      end
    else
      local v, why, away = (types[p.type or 'word'] or types.word)(word, src)
      if v == nil then return nil, why end
      args[i] = v
      if p.type == 'who' then
        target, args.away = v, away
        local allowed
        if away then allowed = R.CanActOnAccount(src, v, away.group) else allowed = R.CanActOn(src, v) end
        if rankCounts(p) and not allowed then return nil, T('higher', away and away.name or GetPlayerName(v)), target end
      end
    end
    if p.type == 'player' and args[i] then
      target = target or args[i]
      if rankCounts(p) and not R.CanActOn(src, args[i]) then return nil, T('higher', GetPlayerName(args[i])), target end
    end
    args[p.name] = args[i]
  end
  return args, nil, target
end

-- Running -------------------------------------------------------------------------------------------

local function isFree(access)
  return access == 'everyone' or type(access) == 'table' and #access == 1 and access[1] == 'everyone'
end

local function run(c, src, words)
  src = tonumber(src) or 0
  if src ~= 0 and not DoesPlayerExist(src) then return end
  if src ~= 0 and not ZEX.Limit(src, 'commands', Config.CommandsPer10s, 10) then
    if ZEX.Limit(src, 'too many', 1, 10) then
      H.Note({ action = c.name, src = src, details = 'too many commands', refused = true })
      answer(src, T('too_fast'), 'error')
    end
    return
  end
  local clean = {}
  for i = 1, math.min(#words, 64) do clean[i] = ZEX.CleanText(words[i], 200) end
  local line = { action = c.key, src = src, details = table.concat(clean, ' ') }
  local function refuse(text)
    line.refused = true
    H.Note(line)
    answer(src, text, 'error')
  end

  if not ZEX.HasAccess(src, c.access) then
    if src ~= 0 and not ZEX.Database.ready then return refuse(T('refused_database')) end
    return refuse(T('refused'))
  end
  local args, why, target = check(c, src, clean)
  if type(target) == 'string' then line.target = target   -- an account that is away
  elseif target then line.target, line.targetName = Players.Identifier(target), GetPlayerName(target) end
  if not args then
    if target then return refuse(why) end   -- aimed higher than them
    return answer(src, why, 'error')
  end
  if not isFree(c.access) then H.Note(line) end
  local ok, r = pcall(c.f, src, args)
  if not ok then
    print(('^1/%s (%s): %s^7'):format(c.name, c.resource, tostring(r)))
    answer(src, T('error'), 'error')
  elseif r == false then
    answer(src, usage(c), 'error')
  end
end

-- The register --------------------------------------------------------------------------------------

-- Who already took this name, outside ZEX?
local function elsewhere(name)
  for _, c in ipairs(GetRegisteredCommands()) do
    if c.name:lower() == name and c.resource ~= GetCurrentResourceName() then return c.resource end
  end
end

local function sayWrong(c)
  local wrong = R.Wrong(c.access)
  if not wrong then return end
  local text = ('"%s": %s This access gives nothing.'):format(c.key, wrong)
  if c.written then ZEX.SayMistake(FILE, { c.key }, text) else print(('^3%s, command %s^7'):format(c.resource, text)) end
end

-- Returns true, or false and why: 'name', 'taken', 'disabled'.
ZEX.Publish('RegisterCommand', function(name, access, f, help, parameters)
  local who = GetInvokingResource() or GetCurrentResourceName()
  local key = type(name) == 'string' and name:lower() or ''
  local mine = C[key]
  name = mine and mine.name or key
  if not name:match('^[%w_%-]+$') or #name > 32 or type(f) == 'nil' then
    print(('^1%s: the command "%s" is refused, its name must be one word^7'):format(who, name))
    return false, 'name'
  end
  if mine == false then return false, 'disabled' end
  local had = commands[name]
  local taken = had and had.resource or elsewhere(name)
  if taken and (taken ~= who or had and had.key ~= key) then
    print(('^1the command /%s is already taken by "%s"%s: "%s" does not get it. Give one of them another name in %s: %s = { enabled = true, name = \'…\' },^7')
      :format(name, taken, had and had.key ~= name and (' (%s)'):format(had.key) or '', who == taken and key or who, FILE, key))
    refused[key] = true
    return false, 'taken'
  end
  local written = mine and mine.access ~= nil
  if written then access = mine.access end
  local c = { key = key, name = name, access = ZEX.Copy(access), written = written, f = f, help = help or '', parameters = ZEX.Copy(parameters) or {}, resource = who }
  commands[name] = c
  if R.Ready then sayWrong(c) end
  RegisterCommand(name, function(src, words)
    if commands[name] == c then run(c, src, words) end
  end, false)
  sendAgain()
  return true
end)

AddEventHandler('onResourceStop', function(resource)
  if resource == GetCurrentResourceName() then return end
  for name, c in pairs(commands) do if c.resource == resource then commands[name] = nil; sendAgain() end end
end)

-- A resource that calls RegisterCommand of ZexM takes the command from ZEX, and its check with it.
-- ZexM does not prevent it: ZEX says it.
AddEventHandler('onResourceStart', function(resource)
  if resource == GetCurrentResourceName() then return end
  SetTimeout(0, function()
    for _, c in ipairs(GetRegisteredCommands()) do
      if c.resource == resource and commands[c.name:lower()] then
        print(('^1"%s" took the command /%s from ZEX: config.commands.lua and the history do not control it any more. In this script, write ZEX.RegisterCommand instead of RegisterCommand, or change the name.^7'):format(resource, c.name))
      end
    end
  end)
end)

-- Once the ranks and the jobs are read: the typing mistakes of the accesses.
-- The lines of config.commands.lua that a part turned off would have read: they are right, nothing is said.
R.Off = {}
for part, names in pairs({ money = { 'money', 'givemoney', 'removemoney', 'setmoney', 'society' }, jobs = { 'job', 'setjob', 'hire', 'promote', 'fire', 'resign', 'society' },
    items = { 'items', 'giveitem', 'removeitem', 'clearinventory' }, nametags = { 'nametag' }, elevators = { 'floor', 'elevator' },
    bans = { 'ban', 'banoffline', 'unban', 'bans' }, licenses = { 'givelicense', 'removelicense' },
    bills = { 'bills', 'paybill' } }) do
  for _, name in ipairs(names) do R.Off[name] = R.Off[name] or not ZEX.Module(part) or (part == 'bills' and not ZEX.Module('money')) or nil end
end
R.Off.nametag = R.Off.nametag or not Config.NameTags.CanHide or nil
function R.Check()
  R.Ready = true
  local known = {}
  for _, c in pairs(commands) do known[c.key] = true; sayWrong(c) end
  for key, line in pairs(C) do
    if line and not known[key] and not refused[key] and not R.Off[key] and ZEX.Module('commands') then
      local other = elsewhere(key)
      ZEX.SayMistake(FILE, { key }, other and ('the command "%s" belongs to "%s", not to ZEX: this line changes nothing.'):format(key, other)
        or ('no script has a command "%s".%s'):format(key, ZEX.Closest(key, known)))
    end
  end
end

-- A command of ZEX. Without a line in config.commands.lua, it is closed and its name is free. Its help is the
-- text help_<name>, its words are the texts arg_<name>.
function ZEX.Command(name, f, parameters)
  if C[name] == nil then
    local left = load('return { ' .. name .. ' = 1 }') and name or ("['%s']"):format(name)
    return print(('^3/%s is closed: it has no line in %s. To add: %s = { enabled = true, name = \'%s\', access = { \'admin\', \'superadmin\', \'owner\' } },^7'):format(name, FILE, left, name))
  end
  local own = {}
  for i, p in ipairs(parameters or {}) do
    own[i] = ZEX.Copy(p)
    if ZEX.HasText('arg_' .. p.name) then own[i].label = T('arg_' .. p.name) end
    own[i].help = p.hint and ZEX.WithCommandNames(T('hint_' .. p.hint)) or p.help
  end
  ZEX.RegisterCommand(name, nil, f, T('help_' .. name), own)
end
