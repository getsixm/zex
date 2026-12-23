-- The account of each job: the money of a company. Kept in zex_society, every move in zex_society_log.
--
--   ZEX.GetSocietyMoney(job)                          the balance, or nil
--   ZEX.AddSocietyMoney(job, amount, reason)          ZEX.RemoveSocietyMoney(job, amount, reason)
--   player.paySociety(job, account, amount, reason)   from the player to the company, in one go
--   player.receiveFromSociety(job, account, amount, reason)
-- They return true and the new balance of the company, or false and why: 'job', 'amount', 'money',
-- 'maximum', 'loading', 'left', 'account', 'disabled'.
--   zex:societyChanged (job, balance, change, reason)
local Players, Database, S = ZEX.Players, ZEX.Database, ZEX.Saving
local M = Players.Methods
local ON = ZEX.Module('jobs') and ZEX.Module('money')
local NONE = 'unemployed'
local Society = {}
ZEX.Society = Society

local accounts = {}   -- job → unit { key, job, balance, rev, written, moves }
local loaded = false

local function whole(n)
  n = type(n) == 'number' and math.tointeger(n)
  return n and n >= 0 and n <= Config.MaxMoney and n or nil
end

local function queries(u, l)
  l[#l + 1] = { [[INSERT INTO zex_society (job, amount, rev) VALUES (?, ?, ?)
    ON DUPLICATE KEY UPDATE amount = IF(VALUES(rev) >= rev, VALUES(amount), amount), rev = GREATEST(rev, VALUES(rev))]], { u.job, u.balance, u.rev } }
  for _, m in ipairs(u.moves) do
    l[#l + 1] = { 'INSERT IGNORE INTO zex_society_log (job, rev, created_at, delta, amount, reason) VALUES (?, ?, ?, ?, ?, ?)', m }
  end
end
local function after(u)
  local left = {}
  for _, m in ipairs(u.moves) do if m[2] > u.written then left[#left + 1] = m end end
  u.moves = left
end

local function unit(job, balance, rev)
  local u = { key = 'society:' .. job, job = job, balance = balance, rev = rev, written = rev, moves = {},
    queries = queries, after = after, keep = function() return true end }
  S.units[u.key], accounts[job] = u, u
  return u
end

-- The account of a job that exists, created at 0 the first time. nil and why.
local function account(job)
  if not ON then return nil, 'disabled' end
  if not loaded then return nil, 'loading' end
  if type(job) ~= 'string' or job == NONE or not ZEX.Jobs.Exists(job) then return nil, 'job' end
  return accounts[job] or unit(job, 0, 0)
end

local function set(u, balance, reason)
  local change = balance - u.balance
  u.balance = balance
  S.Change(u)
  if Config.MoneyHistory then u.moves[#u.moves + 1] = { u.job, u.rev, os.time(), change, balance, reason and tostring(reason):sub(1, 120) or '' } end
  TriggerEvent('zex:societyChanged', u.job, balance, change, reason)
  return true, balance
end

-- Reads every account. Called at the start, before the players.
function Society.Reload()
  if not ON then return true end
  local rows = Database.Read('SELECT job, amount, rev FROM zex_society')
  if not rows then return false end
  for _, l in ipairs(rows) do
    local u = accounts[l.job]
    if not u then unit(l.job, l.amount, l.rev)
    elseif l.rev > u.rev then u.balance, u.rev, u.written = l.amount, l.rev, l.rev end
  end
  loaded = true
  return true
end

ZEX.Publish('GetSocietyMoney', function(job)
  local u = account(job)
  return u and u.balance or nil
end)

local function change(job, amount, reason, sign)
  local u, why = account(job)
  if not u then return false, why end
  local n = whole(amount)
  if not n or n == 0 then return false, 'amount' end
  if sign > 0 and u.balance + n > Config.MaxMoney then return false, 'maximum' end
  if sign < 0 and u.balance < n then return false, 'money' end
  return set(u, u.balance + sign * n, reason)
end
ZEX.Publish('AddSocietyMoney', function(job, amount, reason) return change(job, amount, reason, 1) end)
ZEX.Publish('RemoveSocietyMoney', function(job, amount, reason) return change(job, amount, reason, -1) end)

-- Between a player and a company: both balances are written in the same transaction.
local function move(s, job, account_, amount, reason, toSociety)
  if not M.isOnline(s) then return false, 'left' end
  local u, why = account(job)
  if not u then return false, why end
  local n = whole(amount)
  if not n or n == 0 then return false, 'amount' end
  if not s.record.accounts[account_] then return false, 'account' end
  local ok
  if toSociety then
    if u.balance + n > Config.MaxMoney then return false, 'maximum' end
    ok, why = M.removeAccountMoney(s, account_, n, reason)
    if not ok then return false, why end
    set(u, u.balance + n, reason)
  else
    if u.balance < n then return false, 'money' end
    ok, why = M.addAccountMoney(s, account_, n, reason)
    if not ok then return false, why end
    set(u, u.balance - n, reason)
  end
  S.Link(s.record, u)
  return true, u.balance
end
function M.paySociety(s, job, account_, amount, reason) return move(s, job, account_, amount, reason, true) end
function M.receiveFromSociety(s, job, account_, amount, reason) return move(s, job, account_, amount, reason, false) end
