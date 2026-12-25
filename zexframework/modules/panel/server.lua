-- The control panel of the server: bans, ranks and jobs, for players who are here or away.
--
-- It only talks through the console of the server. One line in, one line out, with the same number:
--   zexpanel {"id":"5f0c1b7e9a42","do":"groups.list"}
--   zexpanel {"id":"5f0c1b7e9a42","ok":true,"data":{…}}
-- A player can never use it, whatever their rank. Every check and every change is done by the functions that
-- the commands already use. The whole contract: zex/docs/PANEL.md, to change together.
local Players, Database, R, B = ZEX.Players, ZEX.Database, ZEX.Ranks, ZEX.Bans

-- What is received ----------------------------------------------------------------------------------

-- Each one returns the clean value, or nil: the request is then refused with the name of the field.
local read = {}
function read.license(v) return type(v) == 'string' and #v <= 64 and v:match('^license:%w+$') end
function read.word(v) return type(v) == 'string' and #v <= 32 and v:match('^[%l%d_]+$') end
function read.whole(v)
  v = type(v) == 'number' and math.tointeger(v)
  return v and v >= 0 and v <= 1000000000 and v or nil
end
local function text(max)
  return function(v)
    if type(v) ~= 'string' or not utf8.len(v) or utf8.len(v) > max then return nil end
    v = ZEX.CleanText(v, max):match('^%s*(.-)%s*$')
    return v ~= '' and v or nil
  end
end
read.reason, read.query, read.name = text(200), text(64), text(40)
function read.duration(v) return type(v) == 'string' and B.Seconds(v) or nil end
-- Who uses the panel. Kept with "panel:" in front: never taken for a player.
function read.author(v)
  v = read.name(v)
  return v and 'panel:' .. v
end

-- What is answered ----------------------------------------------------------------------------------

local function banOf(b)
  return b and { ban = b.id, license = b.license, name = b.name, reason = b.reason, author = b.author, created = b.created, ends = b.ends } or false
end

-- One account, from its line in zex_users. Who is here is read in memory: the database can be a moment late.
-- Nothing about money, places, addresses or other identifiers. Returns nil if the database does not answer.
local function accountOf(user)
  local id = user.identifier
  local r = Players.Record(id)
  local s = r and r.session and r.session.record and r.session
  local identity, job, character
  if r then identity, job, character = r.identity, r.job, r.id
  else
    local l = Database.Read('SELECT id, firstname, lastname, dateofbirth, job, job_grade, on_duty FROM zex_characters WHERE identifier = ? ORDER BY id = ? DESC, id LIMIT 1',
      { id, user.last_character })
    if not l then return nil end
    local c = l[1]
    if c then identity, job, character = c, { name = c.job, grade = c.job_grade, duty = c.on_duty ~= 0 }, c.id end
  end
  local group, fixed = R.OfAccount(id, r and r.group or user.user_group)
  local j = job and ZEX.Jobs.Describe(job)
  return {
    license = id, name = s and s.name or user.name or '', online = s and s.src or false, lastSeen = user.last_seen or 0,
    group = group, groupLocked = fixed, character = character or false,
    identity = identity and (identity.dateofbirth or '') ~= '' and { firstname = identity.firstname, lastname = identity.lastname } or false,
    job = j and { name = j.name, label = j.label, grade = j.grade, gradeLabel = j.gradeLabel } or false,
    ban = banOf(ZEX.IsBanned(id) or nil),
  }
end

local USER = 'SELECT identifier, name, user_group, last_character, last_seen FROM zex_users u'

-- What can be asked ---------------------------------------------------------------------------------
--
-- name → { fields = { name, kind, optional }, f }. f returns what is answered, or nil and why, and more to say.
local actions = {}
local function action(name, fields, f) actions[name] = { fields = fields, f = f } end

local PAGE = { { 'offset', 'whole', true }, { 'limit', 'whole', true } }
-- At most 50 lines at once: a list never makes an endless line.
local function page(d) return d.offset or 0, math.max(1, math.min(d.limit or 25, 50)) end

action('bans.list', PAGE, function(d)
  if not ZEX.Module('bans') then return nil, 'disabled' end
  local l, offset, limit = B.List(), page(d)
  local bans = {}
  for i = offset + 1, math.min(#l, offset + limit) do bans[#bans + 1] = banOf(l[i]) end
  return { total = #l, offset = offset, bans = bans }
end)

action('bans.add', { { 'license', 'license' }, { 'duration', 'duration' }, { 'reason', 'reason' }, { 'author', 'author' } }, function(d)
  if not ZEX.Module('bans') then return nil, 'disabled' end
  local ok, r, number = B.Add(d.license, d.duration, d.reason, 0, d.author)
  if not ok then return nil, r, { ban = number } end
  return { ban = r }
end)

action('bans.remove', { { 'ban', 'whole' }, { 'author', 'author' } }, function(d)
  if not ZEX.Module('bans') then return nil, 'disabled' end
  local ok, r = B.Lift(d.ban, 0, d.author)
  if not ok then return nil, r end
  return { ban = r.id, license = r.license }
end)

-- By a part of the ZexM name, of the name of the character or of the license; or everybody of a rank.
action('players.find', { { 'query', 'query', true }, { 'group', 'word', true }, PAGE[1], PAGE[2] }, function(d)
  if not d.query and not d.group then return nil, 'field', { field = 'query' } end
  if d.group and not R.Exists(d.group) then return nil, 'group' end
  local where, values = {}, {}
  local function add(condition, ...)
    where[#where + 1] = condition
    for _, v in ipairs({ ... }) do values[#values + 1] = v end
  end
  if d.query and d.query:sub(1, 8) == 'license:' then add('INSTR(u.identifier, ?) = 1', d.query)
  elseif d.query then
    add([[(INSTR(LOWER(u.name), LOWER(?)) > 0 OR INSTR(u.identifier, ?) > 8 OR u.identifier IN
      (SELECT c.identifier FROM zex_characters c WHERE c.dateofbirth <> '' AND INSTR(LOWER(CONCAT(c.firstname, ' ', c.lastname)), LOWER(?)) > 0))]],
      d.query, d.query, d.query)
  end
  if d.group then add('u.user_group = ?', d.group) end   -- the database is the only truth
  local offset, limit = page(d)
  table.insert(values, limit + 1)
  table.insert(values, offset)
  local rows = Database.Read(USER .. ' WHERE ' .. table.concat(where, ' AND ') .. ' ORDER BY u.last_seen DESC, u.identifier LIMIT ? OFFSET ?', values)
  if not rows then return nil, 'database' end
  local players = {}
  for i = 1, math.min(#rows, limit) do
    players[i] = accountOf(rows[i])
    if not players[i] then return nil, 'database' end
  end
  return { offset = offset, more = #rows > limit, players = players }
end)

local function accountByLicense(license)
  local rows = Database.Read(USER .. ' WHERE u.identifier = ?', { license })
  if not rows then return nil, 'database' end
  if not rows[1] then return nil, 'account' end
  local a = accountOf(rows[1])
  return a, not a and 'database' or nil
end

-- license, or player: their number in the session.
action('players.get', { { 'license', 'license', true }, { 'player', 'whole', true } }, function(d)
  local license = d.license
  if not license and not d.player then return nil, 'field', { field = 'license' } end
  if not license then
    license = DoesPlayerExist(d.player) and Players.Identifier(d.player)
    if not license then return nil, 'account' end
  end
  return accountByLicense(license)
end)

action('players.setgroup', { { 'license', 'license' }, { 'group', 'word' }, { 'author', 'author' } }, function(d)
  local ok, why = R.Give(d.license, d.group, 0, d.author)
  if not ok then return nil, why == 'rank' and 'group' or why == 'config' and 'locked' or why end
  return accountByLicense(d.license)
end)

action('players.setjob', { { 'license', 'license' }, { 'job', 'word' }, { 'grade', 'whole', true }, { 'author', 'author' } }, function(d)
  local ok, why = ZEX.Jobs.Give(d.license, d.job, d.grade, d.author)
  if not ok then return nil, why end
  return accountByLicense(d.license)
end)

-- The highest first.
action('groups.list', {}, function()
  local groups = {}
  for i, name in ipairs(R.List()) do groups[i] = { name = name, builtIn = R.IsBuiltIn(name) } end
  return { groups = groups }
end)

action('jobs.list', {}, function()
  if not ZEX.Module('jobs') then return nil, 'disabled' end
  local all = {}
  for name, j in pairs(ZEX.GetJobs()) do
    local grades = {}
    for n, g in pairs(j.grades) do grades[#grades + 1] = { grade = n, name = g.name, label = g.label, salary = g.salary } end
    table.sort(grades, function(a, b) return a.grade < b.grade end)
    all[#all + 1] = { name = name, label = j.label, grades = grades }
  end
  table.sort(all, function(a, b) return a.name < b.name end)
  return { jobs = all }
end)

-- The same answers, for the panel of ZexM: it asks through RegisterPanelFramework (see B.Announce).
local function shown(a)
  if not a then return nil end
  local c = a.character and { { id = a.character, name = a.identity and (a.identity.firstname .. ' ' .. a.identity.lastname) or a.name, job = a.job or nil } } or {}
  return { license = a.license, name = a.name, online = a.online, lastSeen = a.lastSeen, group = a.group, groupLocked = a.groupLocked, characters = c }
end
local function ask(name, d)
  if not Database.ready then return nil, 'database' end
  return actions[name].f(d)
end
ZEX.PanelAnswers = {
  -- Without a word or a rank: everybody who came, the last one first.
  find = function(query, offset, limit, group)
    query = read.query(query)
    local r, why = ask('players.find', { query = query or not group and 'license:' or nil, group = group, offset = offset, limit = limit })
    if not r then error('players.find: ' .. tostring(why), 0) end
    for i, a in ipairs(r.players) do r.players[i] = shown(a) end
    return r
  end,
  get = function(license)
    local a, why = ask('players.get', { license = license })
    if not a and why ~= 'account' then error('players.get: ' .. tostring(why), 0) end
    return shown(a)
  end,
  groups = function() return ask('groups.list', {}).groups end,
  setGroup = function(license, group, by)
    local a, why = ask('players.setgroup', { license = license, group = group, author = by })
    return a and true or false, why
  end,
  jobs = ZEX.Module('jobs') and function() return ask('jobs.list', {}).jobs end or nil,
  setJob = ZEX.Module('jobs') and function(license, _, job, grade, by)
    local a, why = ask('players.setjob', { license = license, job = job, grade = grade, author = by })
    return a and true or false, why
  end or nil,
}


-- The door ------------------------------------------------------------------------------------------

-- A quote inside a text is written \u0022: the panel can hide a password written in a line without breaking it.
local function say(answer)
  local line = json.encode(answer):gsub('\\(.)', function(c) if c == '"' then return '\\u0022' end end)
  print('zexpanel ' .. line)
end

local function run(d)
  local a = type(d['do']) == 'string' and actions[d['do']]
  if not a then return nil, 'unknown' end
  if not Database.ready then return nil, 'database' end
  local clean = {}
  for _, field in ipairs(a.fields) do
    local name, kind, optional = field[1], field[2], field[3]
    if d[name] ~= nil then clean[name] = read[kind](d[name]) or nil end
    if clean[name] == nil and not (optional and d[name] == nil) then return nil, 'field', { field = name } end
  end
  return a.f(clean)
end

RegisterCommand('zexpanel', function(source, _, raw)
  if source ~= 0 then return end   -- only the console of the server
  local line = tostring(raw):match('^%S+%s+(.+)$')
  local d = line and #line <= 4000 and json.decode(line)
  local id = type(d) == 'table' and type(d.id) == 'string' and #d.id <= 64 and d.id:match('^[%w_%-]+$')
  if not id then return say({ id = '', ok = false, error = 'request' }) end
  local done, data, why, more = pcall(run, d)
  if not done then
    print(('^1zexpanel %s: %s^7'):format(tostring(d['do']), tostring(data)))
    return say({ id = id, ok = false, error = 'error' })
  end
  if data then return say({ id = id, ok = true, data = data }) end
  local answer = { id = id, ok = false, error = why }
  for k, v in pairs(more or {}) do answer[k] = v end
  say(answer)
end, true)
