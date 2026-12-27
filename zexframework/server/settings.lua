-- The settings. Each one has a good value here; config.lua only changes what it names.
--
-- A mistake never stops the server: the value below is used, and the console says the file, the line
-- and what to write.
local RES = GetCurrentResourceName()
local HOME = { x = -2152.20, y = -5613.62, z = 4.84, h = 186.0 }

local DEFAULTS = {
  Language = 'en',
  Owners = {},
  Start = HOME,
  Starts = {},                 -- several arrival points, one drawn at random; empty: Start
  StartMoney = { money = 500, bank = 5000 },
  Death = { Mode = 'spot', Places = {}, KeyAfter = 3, AutoAfter = 0, NoScreenAfter = 30, Black = 2.5, Key = 38, WarnAfter = 120 },
  Modules = { money = true, jobs = true, items = true, spawn = true, death = true, commands = true, notify = true, interact = true, bans = true, nametags = false, status = true, vehicles = true, licenses = true, bills = true, waypoint = true, elevators = true },
  Notify = { Position = 'minimap', Max = 5, Accent = '#cf1236' },   -- Max: at the same time, the oldest leave first
  Resources = { Notify = 'zex_notify', Interact = 'zex_interact', Target = 'zex_target', Death = 'zex_death', Inventory = '', Character = 'zex_character' },   -- who does it; '': nobody
  NameTags = { Show = 'character', Distance = 12, Max = 8, CanHide = true, Number = false, Health = false, Voice = false, VoiceColor = '#ff2f64' },   -- metres, the most names on the screen, /nametag
  Elevators = {},              -- names and accesses of the floors: modules/elevators/server.lua
  -- Hunger and thirst, out of 100: lost per minute, % of health lost at 0 every DamageEvery seconds, given back after death.
  Status = { Hunger = { Enabled = true, PerMinute = 0.8, Damage = 5 }, Thirst = { Enabled = true, PerMinute = 1.2, Damage = 5 }, DamageEvery = 30, AfterDeath = 50, Regen = 1, RegenEvery = 10, RegenAbove = 50 },

  PlayerBlips = false,         -- true: a point for each other player, on the map and the minimap
  MapName = 'character',       -- the name of a player on the map, theirs and the others': 'character' or 'account'
  Texts = {},                  -- your words in place of some texts: server/texts.lua
  LastPosition = true,         -- false: players always come back to Config.Start
  Camera = 'always',           -- the sky camera on arrival: 'always', 'new' players only or 'never'
  CameraSteps = { 1400, 400, 120 },   -- metres above the player, from the highest view to the last one
  CameraSeconds = 3.0,         -- for all the views together

  MaxMoney = 1000000000000,    -- the most one account can hold
  PayEvery = 30,               -- minutes on duty between two pays; 0: no pay
  PayAccount = 'bank',
  BillAccount = 'bank',        -- the account that pays the bills, and receives the bills of players
  PayFromSociety = false,      -- true: the pay comes out of the account of the job, never more than it holds
  ItemWeight = 30000,          -- what a player can carry, in grams; 0: no limit
  ItemSlots = 40,
  ItemDistance = 3.0,          -- metres: to give, pick up or use a stash
  RenameItems = true,          -- players can give another name to what they carry
  VehicleTrunk = { slots = 30, weight = 60000 },    -- slots = 0: no trunk
  VehicleGlovebox = { slots = 5, weight = 5000 },   -- slots = 0: no glovebox
  Vehicles = { Speed = 1.0, EngineDamage = 1.0, Models = {}, Banned = {}, PerPlayer = 0, CleanEvery = 0, Keep = {}, KeepMax = 60 },   -- 0.7: slower, 2: twice as fast; 0: the engine never breaks
  VehicleDays = 30,            -- days without being opened before the trunk of a vehicle ZEX does not know is erased; 0: never
  GroundMinutes = 15,          -- how long a dropped item stays; 0: until the server restarts
  GroundMax = 1000,            -- the most items on the ground at the same time; 0: no limit
  GroundMaxPlayer = 30,        -- the same, for one player

  Weathers = {
    clear = 'am_clear', sunny = 'am_sunny', fair = 'am_highpressure_su', fog = 'am_fog', thickfog = 'am_veryfoggy',
    shower = 'shower', rain = 'rain', heavyrain = 'am_heavyrain', storm = 'thunderstorm', tropicalstorm = 'am_tropical_storm',
  },
  WeatherSeconds = 30,         -- how long the sky takes to change with /weather

  OwnerCanDoAll = false,       -- true: the owner has every command, even without being written
  RankOrder = { 'owner', 'superadmin', 'admin' },   -- you only kick and ban players below you
  StrictRanks = false,         -- true: the same for every staff command
  CommandsPer10s = 10,         -- per player; the next ones are ignored
  StaffHistory = true,         -- keep staff commands and refusals (table zex_admin_log)
  StaffHistoryDays = 0,        -- 0: for ever
  MoneyHistory = true,         -- keep every money move (table zex_money_log)

  JoinWithoutDatabase = true,  -- false: nobody joins while the database does not answer
  MaxCharacters = 1,           -- characters per account; more than 1: a resource shows the choice (GetCharacters…)
  SaveDelay = 1000,            -- milliseconds between a change and its writing
  BringPerSecond = 2,          -- /bringall: players moved each second
  PositionEvery = 15,          -- seconds between two readings of each position
}

-- Saying what is wrong ------------------------------------------------------------------------------

local mistakes = 0
local files = {}

local function linesOf(file)
  if not files[file] then
    local l = {}
    for s in ((LoadResourceFile(RES, file) or '') .. '\n'):gmatch('(.-)\r?\n') do
      l[#l + 1] = s:gsub('%-%-.*$', '')
    end
    files[file] = l
  end
  return files[file]
end

-- The line where { 'Death', 'Mode' } is written, or nil.
local function lineOf(file, path)
  local l, from, found = linesOf(file), 1, nil
  for _, key in ipairs(path) do
    local pattern = '%f[%w_]' .. tostring(key):gsub('%p', '%%%0') .. '%f[^%w_][\'"%]%s]*='
    for k = from, #l do
      if l[k]:find(pattern) then from, found = k, k break end
    end
  end
  return found
end

function ZEX.SayMistake(file, path, text)
  mistakes = mistakes + 1
  local n = lineOf(file, path)
  print(('^3%s%s: %s^7'):format(file, n and (', line ' .. n) or '', text))
end
function ZEX.Mistakes() return mistakes end

-- ' Did you mean "…"?': the closest known name, if it is really close.
function ZEX.Closest(name, known)
  local chosen, best = nil, 3
  for k in pairs(known) do
    local d = type(k) == 'string' and ZEX.LettersApart(tostring(name):lower(), k:lower()) or 9
    if d < best then chosen, best = k, d end
  end
  return chosen and (' Did you mean "%s"?'):format(chosen) or ''
end

-- The names to propose for an unknown one, three at most: one or two letters away, else those that contain the word.
function ZEX.Near(name, known)
  local l, word = {}, tostring(name):lower():sub(1, 64)
  local whole = word
  for _, k in ipairs(known) do
    local d = ZEX.LettersApart(word, k:lower())
    if d < 3 then l[#l + 1] = { d, k } end
  end
  if #l == 0 then
    word = word:gsub('^weaponspec_', ''):gsub('^weapon_', '')
    for _, k in ipairs(known) do
      if #word >= 3 and k:lower():find(word, 1, true) then l[#l + 1] = { #k + (k:lower():find(whole, 1, true) and 0 or 100), k } end
    end
  end
  table.sort(l, function(a, b) return a[1] < b[1] or a[1] == b[1] and a[2] < b[2] end)
  for i = 1, #l do l[i] = i <= 3 and l[i][2] or nil end
  return l
end

-- What each setting accepts -------------------------------------------------------------------------
--
-- { min, max }, a list of words, or a function that returns what to write (nil: the value is good).
local POINT = '{ x = 0.0, y = 0.0, z = 0.0, h = 0.0 } with numbers'
local function point(p)
  if type(p) == 'table' and type(p.x) == 'number' and type(p.y) == 'number' and type(p.z) == 'number'
    and (p.h == nil or type(p.h) == 'number') then return nil end
  return POINT
end

local function colour(v) if type(v) ~= 'string' or not v:match('^#%x%x%x%x%x%x$') then return 'a colour like \'#ff2f64\'' end end

local function resource(v)
  if type(v) ~= 'string' or v:find('[^%w_%-]') then return 'the name of a resource, or \'\'' end
end

local function models(l)
  local form = 'names of vehicles, like { \'rhino\', \'lazer\' }'
  if type(l) ~= 'table' then return form end
  for _, name in pairs(l) do if type(name) ~= 'string' or not name:match('^[%w_]+$') then return form end end
end

local RULES = {
  Language = function(v)
    if type(v) == 'string' and v:match('^%l[%w_%-]*$') and LoadResourceFile(RES, 'locales/' .. v .. '.lua') then return nil end
    return 'a file of the locales folder: ar, cs, da, de, en, es, fi, fr, he, hu, id, it, nl, no, pl, pt, pt-PT, ro, ru, sv, tr, uk, zh-Hans or zh-Hant'
  end,
  Owners = function(l)
    if type(l) ~= 'table' then return 'a list, like { \'license:abcd\' }' end
    for _, id in pairs(l) do if type(id) ~= 'string' or not id:match('^%w+:%w+$') then return 'licenses, like { \'license:abcd\' }' end end
  end,
  Start = point,
  Starts = function(l)
    if type(l) ~= 'table' then return 'a list of places' end
    for _, p in pairs(l) do if point(p) then return 'places like ' .. POINT end end
  end,
  StartMoney = function(l) if type(l) ~= 'table' then return '{ money = 500, bank = 5000 }' end end,
  Death = {
    Mode = { 'spot', 'location', 'nearest', 'script' },
    Places = function(l)
      if type(l) ~= 'table' then return 'a list of places' end
      for _, p in pairs(l) do if point(p) then return 'places like ' .. POINT end end
    end,
    KeyAfter = { 0, 86400 }, AutoAfter = { 0, 86400 }, NoScreenAfter = { 0, 86400 }, Black = { 0, 10 }, Key = { 0, 400 }, WarnAfter = { 10, 86400 },
  },
  Notify = { Position = { 'minimap', 'top-right', 'top-left', 'bottom-right', 'bottom-left' }, Max = { 1, 20 },
    Accent = function(v) if type(v) ~= 'string' or not v:match('^#%x%x%x%x%x%x$') then return 'a colour like \'#cf1236\'' end end },
  Resources = { Notify = resource, Interact = resource, Target = resource, Death = resource, Inventory = resource, Character = resource },
  NameTags = { Show = { 'character', 'id', 'name' }, Distance = { 1, 100 }, Max = { 1, 32 }, VoiceColor = colour },
  Status = { Hunger = { PerMinute = { 0, 100 }, Damage = { 0, 100 } }, Thirst = { PerMinute = { 0, 100 }, Damage = { 0, 100 } }, DamageEvery = { 5, 3600 }, AfterDeath = { -1, 100 }, Regen = { 0, 100 }, RegenEvery = { 5, 3600 }, RegenAbove = { 0, 100 } },
  -- Read by modules/elevators/server.lua, line by line: a floor with a mistake stays closed.
  Elevators = function(l) if type(l) ~= 'table' then return 'a list between { }' end end,
  Texts = function(l) if type(l) ~= 'table' then return 'a list between { }' end end,
  Camera = { 'new', 'always', 'never' },
  MapName = { 'character', 'account' },
  CameraSteps = function(l)
    local wanted = 'two heights or more, from the highest to the lowest, like { 1400, 400, 120 }'
    if type(l) ~= 'table' or #l < 2 then return wanted end
    for i, h in ipairs(l) do if type(h) ~= 'number' or h < 2 or h > 3000 or i > 1 and h >= l[i - 1] then return wanted end end
  end,
  CameraSeconds = { 1, 60 },
  MaxMoney = { 0, 9000000000000000 },
  PayEvery = { 0, 1440 }, ItemWeight = { 0, 100000000 }, ItemSlots = { 1, 200 }, ItemDistance = { 1, 50 }, GroundMinutes = { 0, 1440 }, GroundMax = { 0, 100000 }, GroundMaxPlayer = { 0, 100000 },
  Vehicles = { Speed = { 0.1, 2 }, EngineDamage = { 0, 10 }, PerPlayer = { 0, 100 }, CleanEvery = { 0, 1440 }, Keep = models, KeepMax = { 0, 1000 }, Banned = models, Models = function(l)
    local form = 'lines like { models = { \'sultan\' }, Speed = 0.8, EngineDamage = 2 }, Speed from 0.1 to 2, EngineDamage from 0 to 10'
    if type(l) ~= 'table' then return form end
    local function between(n, low, high) return n == nil or type(n) == 'number' and n >= low and n <= high end
    for _, g in pairs(l) do
      if type(g) ~= 'table' or type(g.models) ~= 'table' or not between(g.Speed, 0.1, 2) or not between(g.EngineDamage, 0, 10) then return form end
      for _, name in pairs(g.models) do if type(name) ~= 'string' then return form end end
    end
  end },
  VehicleDays = { 0, 3650 }, VehicleTrunk = { slots = { 0, 200 }, weight = { 0, 100000000 } }, VehicleGlovebox = { slots = { 0, 200 }, weight = { 0, 100000000 } },
  RankOrder = function(l)
    if type(l) ~= 'table' or l[1] ~= 'owner' then return 'a list of ranks, from the highest to the lowest, that starts with \'owner\'' end
    for _, name in ipairs(l) do if type(name) ~= 'string' then return 'names of ranks between quotes' end end
  end,
  Weathers = function(l)
    if type(l) ~= 'table' then return 'a list like { rain = \'rain\' }' end
    for word, name in pairs(l) do
      if type(word) ~= 'string' or not word:match('^[%l%d_]+$') or type(name) ~= 'string' then return 'lines like rain = \'rain\', with a word in small letters on the left' end
    end
  end,
  WeatherSeconds = { 0, 3600 }, CommandsPer10s = { 1, 1000 }, StaffHistoryDays = { 0, 36500 }, SaveDelay = { 100, 60000 }, MaxCharacters = { 1, 20 }, BringPerSecond = { 1, 20 }, PositionEvery = { 1, 3600 },
}
local KINDS = { number = 'a number', string = 'a text between quotes', boolean = 'true or false', table = 'a list between { }' }

local function wanted(v, default, rule)
  if type(rule) == 'function' then return rule(v) end
  if type(rule) == 'table' and type(rule[1]) == 'string' then
    for _, word in ipairs(rule) do if word == v then return nil end end
    return '\'' .. table.concat(rule, '\' or \'') .. '\''
  end
  if type(v) ~= type(default) then return KINDS[type(default)] end
  if type(v) == 'number' then
    local min, max = rule and rule[1] or -math.huge, rule and rule[2] or math.huge
    if v ~= v or v < min or v > max then return ('a number between %s and %s'):format(min, max) end
  end
end

local function show(v)
  if type(v) == 'table' then return '{…}' end
  return type(v) == 'string' and ('\'%s\''):format(v) or tostring(v)
end

local function check(values, defaults, rules, path)
  for name, v in pairs(values) do
    local here = { table.unpack(path) }
    here[#here + 1] = name
    local written, default = table.concat(here, '.'), defaults[name]
    if #path == 0 and name == 'Commands' then
      -- config.commands.lua: read by server/commands.lua
    elseif default == nil then
      ZEX.SayMistake('config.lua', here, ('"%s" does not exist.%s Line ignored.'):format(written, ZEX.Closest(name, defaults)))
      values[name] = nil
    else
      local want = wanted(v, default, rules[name])
      if want then
        ZEX.SayMistake('config.lua', here, ('%s = %s is wrong, write %s. Used: %s.'):format(written, show(v), want, type(default) == 'table' and 'the value of ZEX' or show(default)))
        values[name] = nil
      elseif type(default) == 'table' and type(rules[name]) ~= 'function' then
        check(v, default, rules[name] or {}, here)
      end
    end
  end
  for name, default in pairs(defaults) do
    if values[name] == nil then values[name] = ZEX.Copy(default) end
  end
end

-- Reading the two files -----------------------------------------------------------------------------

local function run(file, otherwise)
  local text = LoadResourceFile(RES, file)
  local f, err = nil, 'the file is missing'
  if text then f, err = load(text, '@' .. file, 't') end
  local ok = f ~= nil
  if f then ok, err = pcall(f) end
  if not ok then
    mistakes = mistakes + 1
    print(('^1%s cannot be read: %s^7'):format(file, tostring(err)))
    print(('^1%s^7'):format(otherwise))
  end
end

Config = ZEX.Copy(DEFAULTS)
run('config.lua', 'ZEX uses its own value for every setting it could not read.')
if type(Config) ~= 'table' then Config = {} end
Config.Commands = nil
-- The commands. Servers made before this name keep their commands.lua.
ZEX.CommandsFile = LoadResourceFile(RES, 'config.commands.lua') and 'config.commands.lua' or LoadResourceFile(RES, 'commands.lua') and 'commands.lua' or 'config.commands.lua'

-- A forgotten comma or quote does not close everything: one command is one line, so the lines are read
-- one by one. The wrong ones stay closed and are named. Returns the list, or nil: not written this way.
local function lineByLine(file)
  local text = LoadResourceFile(RES, file)
  if not text or text:find('%-%-%[=*%[') then return end
  local list, inside, n, last = {}, false, 0, nil
  local function wrong(line, name, what)
    mistakes = mistakes + 1
    list[name] = false
    print(('^1%s, line %d: %s /%s is closed until this line is fixed.^7'):format(file, line, what, name))
  end
  for s in (text .. '\n'):gmatch('(.-)\r?\n') do
    n = n + 1
    local line = s:match('^%s*(.-)%s*$')
    if not inside then inside = line:match('^Config%.Commands%s*=%s*{$') ~= nil
    elseif line:match('^}') then return list
    elseif line ~= '' and not line:match('^%-%-') then
      local name = line:match('^%[?[\'"]?([%w_%-]+)[\'"]?%]?%s*=')
      local f = name and load('return {' .. line .. '\n}', '', 't', {})
      local ok, r = pcall(f or error)
      if not name then return end
      if last and not last.comma then wrong(last.n, last.name, 'a comma is missing at the end.') end
      if ok and r[name] ~= nil then list[name] = r[name] else wrong(n, name, 'a quote, a comma or a bracket is missing.') end
      last = { n = n, name = name, comma = not ok or load('return {' .. line .. '\n x = 1 }', '', 't', {}) ~= nil }
    end
  end
end

do
  local file = ZEX.CommandsFile
  local text = LoadResourceFile(RES, file)
  if text and not load(text, '@' .. file, 't') then Config.Commands = lineByLine(file) end
  if Config.Commands == nil then run(file, 'Every command of ZEX is closed until this file is fixed.') end
end
if type(Config) ~= 'table' then Config = {} end
check(Config, DEFAULTS, RULES, {})
if type(Config.Commands) ~= 'table' then
  if Config.Commands ~= nil then ZEX.SayMistake(ZEX.CommandsFile, { 'Commands' }, 'Config.Commands must be a list between { }. Every command of ZEX is closed.') end
  Config.Commands = {}
end

-- The accounts: { money = 500 }, or { dirty = { label = 'Dirty money', start = 0 } }. Each becomes
-- { label, start, item }. "money" and "bank" always exist. item = true: the player carries it in the
-- inventory, like the cash ("money"); they can give it, drop it or put it in a trunk.
do
  local accounts = {}
  for name, v in pairs(Config.StartMoney) do
    local a = type(v) == 'table' and v or { start = v }
    local start = a.start == nil and 0 or a.start
    local function say(text) ZEX.SayMistake('config.lua', { 'StartMoney', name }, ('StartMoney.%s: %s'):format(tostring(name), text)) end
    if type(name) ~= 'string' or not name:match('^[%l%d_]+$') or #name > 32 then
      say('the name of an account only has small letters, digits and _. Line ignored.')
    else
      if not (type(start) == 'number' and math.tointeger(start) and start >= 0 and start <= Config.MaxMoney) then
        say(('%s is wrong, write a whole number. Used: 0.'):format(show(start)))
        start = 0
      end
      if a.label ~= nil and type(a.label) ~= 'string' then say('label must be a text between quotes.'); a.label = nil end
      if a.item ~= nil and type(a.item) ~= 'boolean' then say('item must be true or false.'); a.item = nil end
      if a.item == nil then a.item = name == 'money' end
      accounts[name] = { label = a.label, start = math.tointeger(start), item = a.item }
    end
  end
  for _, name in ipairs({ 'money', 'bank' }) do accounts[name] = accounts[name] or { start = 0, item = name == 'money' } end
  Config.Accounts = accounts
end
if Config.Modules.money and not Config.Accounts[Config.PayAccount] then
  ZEX.SayMistake('config.lua', { 'PayAccount' }, ('PayAccount = \'%s\': this account is not in StartMoney. Used: \'bank\'.'):format(tostring(Config.PayAccount)))
  Config.PayAccount = 'bank'
end
if Config.Modules.money and not Config.Accounts[Config.BillAccount] then
  ZEX.SayMistake('config.lua', { 'BillAccount' }, ('BillAccount = \'%s\': this account is not in StartMoney. Used: \'bank\'.'):format(tostring(Config.BillAccount)))
  Config.BillAccount = 'bank'
end
if (Config.Death.Mode == 'location' or Config.Death.Mode == 'nearest') and not Config.Death.Places[1] then
  ZEX.SayMistake('config.lua', { 'Death', 'Places' }, ('Death.Mode = \'%s\' needs a place in Places. Players get up where they died.'):format(Config.Death.Mode))
  Config.Death.Mode = 'spot'
end

if Config.Resources.Inventory ~= '' then Config.Modules.items = false end   -- another resource keeps the items

-- The parts that can be turned off. Off: their functions stay and answer "no".
function ZEX.Module(name) return Config.Modules[name] end
-- Is the resource of this part running?
function ZEX.Provided(part)
  local name = Config.Resources[part]
  return name ~= '' and GetResourceState(name) == 'started'
end
-- The resources that show things, for the games of the players (client/resources.lua).
function ZEX.Resources()
  local r = Config.Resources
  return { Notify = ZEX.Module('notify') and r.Notify or '', Interact = ZEX.Module('interact') and r.Interact or '', Target = r.Target, Death = r.Death }
end
