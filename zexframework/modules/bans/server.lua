-- The bans. They are on the license of the ZexM account, never on an address or a computer.
--
--   ZEX.Ban(who, duration, reason, by)   who: a player number or a license. duration: '30m', '12h', '7d', 'perm'.
--                                        by: the player who asks, optional; their rank is then checked.
--                                        Returns true and the number of the ban, or false and why.
--   ZEX.Unban(number, by)                Returns true, or false and why.
--   ZEX.IsBanned(who)                    The current ban, or false. At once.
-- Ban and Unban wait for the database: call them in a thread.
--
-- Table zex_bans: one line per ban, kept for ever. ends_at = 0: for good. lifted_at = 0: not lifted.
-- The current ones are also kept here: ZexM wants the answer at once when a player connects. The end is
-- checked at that moment, nothing runs meanwhile.
local Database, R, H, T = ZEX.Database, ZEX.Ranks, ZEX.History, ZEX.Text
local ON = ZEX.Module('bans')
local B = {}
ZEX.Bans = B
local current = {}   -- license → ban
local known = false  -- the table has been read once
local working = {}   -- license → true: being written
local changes = 0    -- a reading that started before a change is too old

-- ZexM keeps a copy of the current bans: it refuses with it while ZEX is stopped (an update, a restart).
local function changed()
  if BansChanged then BansChanged() end
end

local UNITS = { m = 60, h = 3600, d = 86400 }
local LONGEST = 3650 * 86400

-- '7d' → seconds, 0 for 'perm'. nil if it is not a duration.
function B.Seconds(word)
  word = tostring(word):lower()
  if word == 'perm' then return 0 end
  local n, unit = word:match('^(%d+)([mhd])$')
  n = n and #n < 9 and math.tointeger(tonumber(n)) * UNITS[unit]
  return n and n > 0 and n <= LONGEST and n or nil
end

-- 604800 → "7 d", rounded up.
function B.Duration(seconds)
  if seconds <= 0 then return T('duration_perm') end
  if seconds >= 2 * 86400 or seconds == 86400 then return T('duration_d', math.ceil(seconds / 86400)) end
  if seconds >= 2 * 3600 or seconds == 3600 then return T('duration_h', math.ceil(seconds / 3600)) end
  return T('duration_m', math.ceil(seconds / 60))
end

-- A date as the language of the server writes it, at the time of the server.
function B.Date(at)
  local d = os.date('*t', at)
  local values = { YYYY = ('%04d'):format(d.year), MM = ('%02d'):format(d.month), DD = ('%02d'):format(d.day), hh = ('%02d'):format(d.hour), mm = ('%02d'):format(d.min) }
  return (T('date'):gsub('%a+', values))
end

-- What the player reads.
local function message(ban)
  if ban.ends == 0 then return T('ban_forever', ban.reason, ban.id) end
  return T('ban_until', B.Date(ban.ends), B.Duration(ban.ends - os.time()), ban.reason, ban.id)
end

local COLUMNS = 'SELECT id, license, name, reason, author, created_at, ends_at FROM zex_bans WHERE lifted_at = 0 AND (ends_at = 0 OR ends_at > ?)'
local function toBan(row)
  return { id = row.id, license = row.license, name = row.name, reason = row.reason, author = row.author, created = row.created_at, ends = row.ends_at }
end

function B.Reload()
  if not ON then return true end
  local n = changes
  local rows = Database.Read(COLUMNS .. ' ORDER BY id', { os.time() })
  if not rows then return false end
  if n ~= changes then return B.Reload() end
  local new = {}
  for _, row in ipairs(rows) do new[row.license] = toBan(row) end
  current, known = new, true
  changed()
  return true
end

local function active(license)
  local ban = current[license]
  if ban and ban.ends ~= 0 and ban.ends <= os.time() then current[license], ban = nil, nil end
  return ban
end

-- Reads it again: another server or the owner may have changed the table. The old answer stays if the
-- database does not answer.
local function refresh(license)
  local n = changes
  local rows = Database.Read(COLUMNS .. ' AND license = ? ORDER BY id DESC LIMIT 1', { os.time(), license })
  if rows and n == changes then
    local before, after = current[license], rows[1] and toBan(rows[1]) or nil
    current[license] = after
    if (before and before.id) ~= (after and after.id) then changed() end
  end
  return active(license)
end

-- Called before the character of a player is read: the text to refuse them, or nil. The table is also
-- read again, without making them wait: a ban of another server removes them a moment later.
function B.Refusal(src, license)
  if not ON then return end
  local ban = active(license)
  if ban then return message(ban) end
  CreateThread(function()
    ban = refresh(license)
    if ban and ZEX.Players.Identifier(src) == license then DropPlayer(src, message(ban)) end
  end)
end

-- The current bans, the latest first.
function B.List()
  local l = {}
  for _, license in ipairs(ZEX.Keys(current)) do l[#l + 1] = active(license) end
  table.sort(l, function(a, b) return a.id > b.id end)
  return l
end

-- Who did it: a license, 'console' or the name of a resource.
local function author(by, resource)
  return ZEX.CleanText(by ~= 0 and ZEX.Players.Identifier(by) or resource or 'console', 64)
end

local function present(license)
  for _, id in ipairs(GetPlayers()) do
    id = tonumber(id)
    if ZEX.Players.Identifier(id) == license then return id end
  end
end

local function ban(license, seconds, reason, by, from)
  reason = ZEX.CleanText(reason or '', 200):match('^%s*(.-)%s*$')
  if reason == '' then return false, 'reason' end
  if by ~= 0 and license == ZEX.Players.Identifier(by) then return false, 'yourself' end
  local rows = Database.Read('SELECT user_group, name FROM zex_users WHERE identifier = ?', { license })
  if not rows then return false, 'database' end
  local here = present(license)
  if by ~= 0 and not rows[1] and not here then return false, 'license' end
  local ok, why = R.CanBan(by, license, rows[1] and rows[1].user_group or 'user')
  if not ok then return false, why end
  local old = refresh(license)
  if old then return false, 'banned', old.id end

  local now = os.time()
  local b = { license = license, name = ZEX.CleanText(here and GetPlayerName(here) or rows[1] and rows[1].name or '', 64), reason = reason,
    author = author(by, from), created = now, ends = seconds == 0 and 0 or now + seconds }
  b.id = Database.Insert('INSERT INTO zex_bans (license, name, reason, author, created_at, ends_at) VALUES (?, ?, ?, ?, ?, ?)',
    { b.license, b.name, b.reason, b.author, b.created, b.ends })
  if not b.id then return false, 'database' end
  current[license], changes = b, changes + 1
  changed()
  if from then H.Note({ action = 'ban', src = by, author = from, target = license, targetName = b.name, details = reason }) end
  for _, id in ipairs(GetPlayers()) do
    if ZEX.Players.Identifier(id) == license then DropPlayer(tonumber(id), message(b)) end
  end
  TriggerEvent('zex:banned', ZEX.Copy(b))
  return true, b.id
end

-- One ban at a time per account: two commands at the same moment do not make two bans.
function B.Add(license, seconds, reason, by, from)
  while working[license] do Wait(50) end
  working[license] = true
  local ok, done, why, id = pcall(ban, license, seconds, reason, by, from)
  working[license] = nil
  if not ok then error(done, 0) end
  return done, why, id
end

-- Returns true and the ban, or false and why.
function B.Lift(number, by, from)
  local rows = Database.Read(COLUMNS .. ' AND id = ?', { os.time(), number })
  if not rows then return false, 'database' end
  if not rows[1] then return false, 'ban' end
  local b = toBan(rows[1])
  b.liftedBy, b.lifted = author(by, from), os.time()
  if not Database.Read('UPDATE zex_bans SET lifted_by = ?, lifted_at = ? WHERE id = ? AND lifted_at = 0', { b.liftedBy, b.lifted, number }) then return false, 'database' end
  changes = changes + 1
  if current[b.license] and current[b.license].id == b.id then current[b.license] = nil end
  changed()
  if from then H.Note({ action = 'unban', src = by, author = from, target = b.license, targetName = b.name, details = '#' .. b.id }) end
  TriggerEvent('zex:unbanned', ZEX.Copy(b))
  return true, b
end

-- Called once, when the table has been read: from then on, ZEX is the only list of bans of the server. ZexM
-- (the panel, BanPlayer, UnbanPlayer, GetBans) goes through it, and gives it the bans of bans.json, once.
function B.Announce()
  if not RegisterPanelFramework then return end
  local panel = not ON and { title = 'ZEX' } or {   -- without the bans of ZEX: ZexM keeps its own
    title = 'ZEX',
    bans = B.List,
    ban = function(license, duration, reason, by)
      local seconds = B.Seconds(duration)
      if not seconds then return false, 'duration' end
      return B.Add(license, seconds, reason, 0, by)
    end,
    unban = function(number, by)
      local ok, why = B.Lift(number, 0, by)
      return ok, not ok and why or nil
    end,
  }
  for name, f in pairs(ZEX.PanelAnswers or {}) do panel[name] = f end
  RegisterPanelFramework(panel)
end

-- A player number or a license → license.
local function licenseOf(who)
  if type(who) == 'string' and who:match('^license:%w+$') then return who end
  return tonumber(who) and DoesPlayerExist(tonumber(who)) and ZEX.Players.Identifier(tonumber(who)) or nil
end

ZEX.Publish('Ban', function(who, duration, reason, by)
  local from = GetInvokingResource() or GetCurrentResourceName()
  if not ON then return false, 'disabled' end
  local license, seconds = licenseOf(who), B.Seconds(duration)
  if not license then return false, 'left' end
  if not seconds then return false, 'duration' end
  if type(reason) ~= 'string' then return false, 'reason' end
  return B.Add(license, seconds, reason, tonumber(by) or 0, from)
end)

ZEX.Publish('Unban', function(number, by)
  local from = GetInvokingResource() or GetCurrentResourceName()
  if not ON then return false, 'disabled' end
  number = math.tointeger(tonumber(number))
  if not number then return false, 'ban' end
  local ok, why = B.Lift(number, tonumber(by) or 0, from)
  return ok, not ok and why or nil
end)

ZEX.Publish('IsBanned', function(who)
  local license = ON and licenseOf(who)
  return license and ZEX.Copy(active(license)) or false
end)

if not ON then return end

-- Refused before anything is read for them. A ban written meanwhile by another server is found a moment
-- later, when their record is asked for (server/players.lua).
AddEventHandler('playerConnecting', function(name, refuse)
  local license = ZEX.Players.Identifier(source)
  local b = license and active(license)
  if not b and (known or not Database.IsNeededToJoin()) then return end   -- not read yet: nobody knows who is banned
  refuse(b and message(b) or Database.Refusal(name))
  CancelEvent()
  if b then CreateThread(function() refresh(license) end) end   -- lifted by hand in the table: the next try is the good one
end)
