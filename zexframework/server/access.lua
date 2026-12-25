-- The ranks, and the only function that says yes or no: ZEX.HasAccess.
--
-- The server decides at each request, with the rank it read itself for the account of the player.
-- Everything that is not allowed is refused: unknown rank, typing mistake, silent database, empty list.
-- A rank never opens anything by itself: it must be written on the line of the command.
local Players, Database, H = ZEX.Players, ZEX.Database, ZEX.History
local M, Fields = Players.Methods, Players.Fields

local R = {}
ZEX.Ranks = R
local BUILT_IN = { 'user', 'admin', 'superadmin', 'owner' }
local exists = {}
for _, name in ipairs(BUILT_IN) do exists[name] = true end

-- 0: player; 1: a rank missing from RankOrder; then higher and higher.
local levels = {}
for i, name in ipairs(Config.RankOrder) do levels[name] = #Config.RankOrder - i + 2 end
local function level(rank)
  return rank == 'user' and 0 or levels[rank] or 1
end

-- Config.Owners only starts things: the first time each license joins, it becomes owner in the database,
-- once (remembered by the server). After that, only the database counts, like any other rank.
local owners = {}
for _, id in pairs(Config.Owners) do owners[id] = true end

function R.Exists(name) return exists[name] == true end
function R.List()
  local l = {}
  for name in pairs(exists) do l[#l + 1] = name end
  table.sort(l, function(a, b) if level(a) ~= level(b) then return level(a) > level(b) end return a < b end)
  return l
end

-- The rank of a player. nil if the server does not know them yet: nothing is allowed then.
-- Without a database, the licenses of Config.Owners are owners, so that the server can still be run.
function R.Of(src)
  local id = Players.Identifier(src)
  local s = Players.Session(src)
  if not s or s.identifier ~= id then return id and owners[id] and 'owner' or nil end
  return exists[s.record.group] and s.record.group or 'user'
end
function Fields.group(s) return exists[s.record.group] and s.record.group or 'user' end
function M.getGroup(s) return Fields.group(s) end

-- player.hasGroup('admin', 'helper'): do they have one of these ranks? No rank contains another one.
function M.hasGroup(s, ...)
  local mine = Fields.group(s)
  for _, name in ipairs({ ... }) do if name == mine then return true end end
  return false
end

-- Is this player below them (kick, ban; every staff command with Config.StrictRanks)? On yourself: yes.
-- On someone else: only if they are below. The console and the owner: always.
function R.CanActOn(src, target)
  if src == 0 or src == target then return true end
  local a, b = R.Of(src), R.Of(target) or 'user'
  return a == 'owner' or a ~= nil and level(a) > level(b)
end

-- The same for an account that is not here. group: the one the database keeps.
function R.CanActOnAccount(src, identifier, group)
  if src == 0 then return true end
  local a, b = R.Of(src), exists[group] and group or 'user'
  return a == 'owner' or a ~= nil and level(a) > level(b)
end

-- Can this account be banned by `src` (0: the console or a resource)? An owner never is. The others: only
-- someone below you, here or not.
function R.CanBan(src, identifier, group)
  if group == 'owner' then return false, 'is_owner' end
  if src == 0 then return true end
  local rank = R.Of(src)
  if not rank or level(rank) <= level(exists[group] and group or 'user') then return false, 'higher' end
  return true
end

-- The accesses --------------------------------------------------------------------------------------
--
-- 'everyone'                                everyone
-- 'admin'                                   this rank
-- { job = 'agency', grade = 1 }             this job, from this grade
-- { 'admin', 'helper', { job = 'agency' } } one or the other

local function isJob(a)
  return type(a) == 'table' and type(a.job) == 'string' and (a.grade == nil or type(a.grade) == 'number')
end

-- What is wrong in an access, or nil. A wrong access gives nothing: it is only pointed out.
function R.Wrong(access)
  if access == nil then return 'no access is written.' end
  if type(access) ~= 'table' or access.job ~= nil then access = { access } end
  if next(access) == nil then return 'the list is empty.' end
  for _, a in pairs(access) do
    if type(a) == 'string' then
      if a ~= 'everyone' and not exists[a] then
        local known = ZEX.Copy(exists)
        known.everyone = true
        return ('the rank "%s" does not exist.%s'):format(a, ZEX.Closest(a, known))
      end
    elseif not isJob(a) then
      return 'write a rank between quotes, or { job = \'…\', grade = 0 }.'
    elseif not ZEX.Jobs.Exists(a.job, a.grade) then
      return ('the job "%s"%s does not exist.'):format(a.job, a.grade and ' grade ' .. tostring(a.grade) or '')
    end
  end
end

local function allowed(src, access)
  if src == 0 then return true end
  local rank = R.Of(src)
  if rank == 'owner' and Config.OwnerCanDoAll then return true end
  if type(access) ~= 'table' or access.job ~= nil then access = { access } end
  local s = Players.Session(src)
  for _, a in pairs(access) do
    if a == 'everyone' then return true end
    if type(a) == 'string' then
      if rank ~= nil and a == rank then return true end
    elseif isJob(a) and s and M.hasJob(s, a.job, a.grade) then
      return true
    end
  end
  return false
end

-- ZEX.HasAccess(source, access, what): to ask on the server before each reserved action.
-- `what`, optional: what they wanted to do; a refusal is then kept in the history.
ZEX.Publish('HasAccess', function(src, access, what)
  src = tonumber(src)
  if not src or (src ~= 0 and not DoesPlayerExist(src)) then return false end
  local yes = allowed(src, access)
  if not yes and what and ZEX.Limit(src, 'refusals', 5, 10) then
    H.Note({ action = 'access', src = src, details = ('%s: %s'):format(GetInvokingResource() or 'zexframework', tostring(what)), refused = true })
  end
  return yes
end)

-- n requests per `seconds`, per player and per subject.
local buckets = {}
function ZEX.Limit(src, subject, n, seconds)
  buckets[src] = buckets[src] or {}
  local t, b = GetGameTimer() / 1000, buckets[src][subject]
  if not b then b = { left = n, t = t }; buckets[src][subject] = b end
  b.left = math.min(n, b.left + (t - b.t) * n / seconds)
  b.t = t
  if b.left < 1 then return false end
  b.left = b.left - 1
  return true
end
AddEventHandler('playerDropped', function() buckets[tonumber(source)] = nil end)

-- Reading and changing ------------------------------------------------------------------------------

local function set(s, new, old)
  s.record.group = new
  local rank = Fields.group(s)
  if rank == old then return end
  TriggerClientEvent('zex:group', s.src, rank)
  TriggerEvent('zex:groupChanged', s.src, rank, old)
  if ZEX.SendCommands then ZEX.SendCommands(s.src) end
end

-- Reads the ranks again, and the rank of each player here. A deleted rank: its players become user
-- again, in the database too; creating a rank with the same name later gives nothing back.
function R.Reload()
  local rows = Database.Read('SELECT name FROM zex_ranks ORDER BY name')
  if not rows then return false end
  local new = {}
  for _, name in ipairs(BUILT_IN) do new[name] = true end
  for _, l in ipairs(rows) do
    local clean = ZEX.CleanName(l.name, 32)
    if not clean then
      print(('^3zex_ranks: "%s" is not the name of a rank (small letters, digits, _). Ignored.^7'):format(tostring(l.name)))
    else
      if clean ~= l.name then print(('^3zex_ranks: "%s" is read as "%s"^7'):format(l.name, clean)) end
      new[clean] = true
    end
  end
  local used = Database.Read('SELECT user_group, COUNT(*) AS n FROM zex_users GROUP BY user_group')
  if not used then return false end
  for _, u in ipairs(used) do
    if not new[u.user_group] then
      local clean = ZEX.CleanName(u.user_group, 32)
      local becomes = clean and new[clean] and clean ~= 'owner' and clean or 'user'
      if not Database.Transaction({
        { 'UPDATE zex_users SET user_group = ? WHERE user_group = ?', { becomes, u.user_group } },
        H.Query({ action = 'rank deleted', before = u.user_group, after = becomes, details = ('%d account(s)'):format(u.n) }),
      }) then return false end
      print(('^3the rank "%s" does not exist any more: %d account(s) become %s^7'):format(u.user_group, u.n, becomes))
    end
  end
  local before = {}
  for _, s in ipairs(Players.Sessions()) do before[s] = Fields.group(s) end
  exists = new
  for _, s in ipairs(Players.Sessions()) do
    local l = Database.Read('SELECT user_group FROM zex_users WHERE identifier = ?', { s.identifier })
    if l and l[1] and before[s] then set(s, l[1].user_group, before[s]) end
  end
  return true
end

-- The rank of an account, here or not, from what the database keeps. Second value: never locked any more.
function R.OfAccount(_, kept)
  return exists[kept] and kept or 'user', false
end
function R.IsBuiltIn(name)
  for _, b in ipairs(BUILT_IN) do if b == name then return true end end
  return false
end

-- Gives a rank to an account, here or not. src: who asks (0: the console). by: the name kept in the history for the console.
-- Any player, here or not. The console and an owner give any rank, owner too; the others only below them.
-- Returns true, or false and why: 'rank', 'owner', 'not_allowed', 'account', 'database'.
function R.Give(identifier, new, src, by)
  if not exists[new] then return false, 'rank' end
  local l = Database.Read('SELECT user_group, name FROM zex_users WHERE identifier = ?', { identifier })
  if not l then return false, 'database' end
  if not l[1] then return false, 'account' end
  local old = exists[l[1].user_group] and l[1].user_group or 'user'
  if src ~= 0 and R.Of(src) ~= 'owner' then
    if new == 'owner' or old == 'owner' then return false, 'owner' end
    local rank = R.Of(src)
    if not rank or not levels[rank] or level(rank) <= level(old) or level(rank) <= level(new) then return false, 'not_allowed' end
  end
  -- The rank and its trace are written together. Nothing changes in the game if the database refuses.
  if not Database.Transaction({
    { 'UPDATE zex_users SET user_group = ? WHERE identifier = ?', { new, identifier } },
    H.Query({ action = 'rank', src = src, author = by, target = identifier, targetName = l[1].name, before = old, after = new }),
  }) then return false, 'database' end
  local r = Players.Record(identifier)   -- also a player who is joining at this moment
  if r and r.session and r.session.record then set(r.session, new, Fields.group(r.session)) elseif r then r.group = new end
  return true
end

-- player.setGroup('admin', by): from a resource. `owner` is only given in the server console or by an
-- owner (setgroup). In a thread.
function M.setGroup(s, new, by)
  if not M.isOnline(s) then return false, 'left' end
  if new == 'owner' or Fields.group(s) == 'owner' then return false, 'owner' end
  return R.Give(s.identifier, new, tonumber(by) or 0)
end

-- Config.Owners, the first time this license joins: owner in the database, once. Before its rank is read.
function R.Seed(s)
  local key = 'owner_seeded:' .. s.identifier
  if not owners[s.identifier] or GetResourceKvpString(key) == '1' then return end
  if s.record.group ~= 'owner' then
    if not Database.Transaction({
      { 'UPDATE zex_users SET user_group = ? WHERE identifier = ?', { 'owner', s.identifier } },
      H.Query({ action = 'rank', src = 0, author = 'config.lua', target = s.identifier, targetName = s.name, before = s.record.group, after = 'owner' }),
    }) then return end   -- tried again next time
    s.record.group = 'owner'
    print(('^2%s becomes owner, from Config.Owners (once: after this, only the database counts)^7'):format(s.name))
  end
  SetResourceKvp(key, '1')
end

-- A new server has no owner: the console says what to write, for the first players only.
local said = 0
function R.SayOwner(src)
  if said >= 3 or next(owners) then return end
  local l = Database.Read("SELECT COUNT(*) AS n FROM zex_users WHERE user_group = 'owner'")
  if not l or not l[1] or l[1].n > 0 then return end
  said = said + 1
  local command = ZEX.CommandName('setgroup')
  print(command and ('^2This server has no owner yet. If %s is you, write here: %s %d owner^7'):format(GetPlayerName(src), command, src)
    or '^2This server has no owner yet. Write your license in config.lua: Config.Owners = { \'license:…\' }^7')
end

function R.Create(name, src)
  local clean = ZEX.CleanName(name, 32)
  if not clean then return false, 'rank' end
  if exists[clean] then return false, 'exists', clean end
  if not Database.Transaction({
    { 'INSERT INTO zex_ranks (name) VALUES (?)', { clean } },
    H.Query({ action = 'rank created', src = src, after = clean }),
  }) then return false, 'database' end
  exists[clean] = true
  return true, clean
end
function R.Delete(name, src)
  if R.IsBuiltIn(name) then return false, 'built_in' end
  if not exists[name] then return false, 'rank' end
  if not Database.Transaction({
    { 'DELETE FROM zex_ranks WHERE name = ?', { name } },
    H.Query({ action = 'rank deleted', src = src, before = name }),
  }) then return false, 'database' end
  if not R.Reload() then return false, 'database' end
  return true
end

-- ACE groups ----------------------------------------------------------------------------------------

-- Each player is in the ACE group of their rank: group.owner, group.admin… (identifier.license:… → group.<rank>).
-- server.cfg gives the rights, as on FiveM: add_ace group.owner command allow lets an owner type the console
-- commands (ensure, stop, exec…) in F8. Only with an engine that has AddPrincipal (ZexM 21/12 and later).
local inGroup = {}   -- src → { principal, group }

local function joinGroup(src, rank)
  if type(AddPrincipal) ~= 'function' then return end
  local license = ZEX.Players.Identifier(src)
  local was = inGroup[src]
  if was and was[2] == 'group.' .. tostring(rank) then return end
  if was then RemovePrincipal(was[1], was[2]) end
  inGroup[src] = nil
  if not license or not rank then return end
  local principal, group = 'identifier.' .. license, 'group.' .. rank
  if AddPrincipal(principal, group) then inGroup[src] = { principal, group } end
end

AddEventHandler('zex:playerLoaded', function(src, p) joinGroup(src, p and p.group) end)
AddEventHandler('zex:groupChanged', function(src, rank) joinGroup(src, rank) end)
AddEventHandler('zex:playerDropped', function(src) joinGroup(src, nil) end)
AddEventHandler('onResourceStop', function(name)   -- the rights of a rank stop with ZEX; they come back when it starts
  if name ~= GetCurrentResourceName() then return end
  for src in pairs(inGroup) do joinGroup(src, nil) end
end)
