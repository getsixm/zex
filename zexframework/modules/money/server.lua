-- The money of the players. Checking and changing are done in one go, without ever pausing: two
-- requests at the same time pass one after the other. A balance is never negative.
local Players = ZEX.Players
local M = Players.Methods

function ZEX.AccountLabel(name)
  local label = Config.Accounts[name] and Config.Accounts[name].label
  if label then return label end
  local key = 'account_' .. name
  local text = ZEX.Text(key)
  return text ~= key and text or name
end

if not ZEX.Module('money') then
  local said
  local function off()
    if not said then said = true; print('^3a resource asks for the money of a player, but Config.Modules.money is off (config.lua)^7') end
    return false, 'disabled'
  end
  for _, name in ipairs({ 'addMoney', 'removeMoney', 'setMoney', 'addAccountMoney', 'removeAccountMoney', 'setAccountMoney', 'payPlayer' }) do M[name] = off end
  ZEX.Publish('ChangeMoneyByIdentifier', off)
  function M.getMoney() off(); return 0 end
  M.getAccountMoney = M.getMoney
  function M.getAccounts() return {} end
  return
end

-- An amount: a whole number, never negative, not more than the maximum.
local function whole(n)
  n = type(n) == 'number' and math.tointeger(n)
  return n and n >= 0 and n <= Config.MaxMoney and n or nil
end

-- The only place where a balance changes.
local function write(r, account, balance, reason)
  local a = r.accounts[account]
  local change = balance - a.balance
  if change == 0 then return 0 end
  a.balance = balance
  a.rev = ZEX.Saving.Change(r)
  if Config.MoneyHistory then
    r.moves[#r.moves + 1] = { r.id, a.rev, os.time(), account, change, balance, reason and tostring(reason):sub(1, 120) or '' }
  end
  if Players.OnBalance then Players.OnBalance(r) end   -- money shown as an item
  return change
end
local function set(s, account, balance, reason)
  local change = write(s.record, account, balance, reason)
  if change == 0 then return true end
  TriggerClientEvent('zex:account', s.src, account, balance, change)
  TriggerEvent('zex:accountChanged', s.src, account, balance, change, reason)
  return true
end

-- Money that moved as an item: the slots are already right, the balance follows.
function Players.CashMoved(s, account, change, reason)
  return set(s, account, s.record.accounts[account].balance + change, reason)
end

-- Returns the account of the record, or nil and why: 'left', 'account', 'amount'.
local function check(s, account, amount)
  if not M.isOnline(s) then return nil, 'left' end
  local a = s.record.accounts[account]
  if not a then return nil, 'account' end
  if not whole(amount) then return nil, 'amount' end
  return a, math.tointeger(amount)
end

-- These three functions return true, or false and why. `reason`: a word kept in the history.
function M.addAccountMoney(s, account, amount, reason)
  local a, n = check(s, account, amount)
  if not a then return false, n end
  if n == 0 then return false, 'amount' end
  if a.balance + n > Config.MaxMoney then return false, 'maximum' end
  return set(s, account, a.balance + n, reason)
end
function M.removeAccountMoney(s, account, amount, reason)
  local a, n = check(s, account, amount)
  if not a then return false, n end
  if n == 0 then return false, 'amount' end
  if a.balance < n then return false, 'money' end
  return set(s, account, a.balance - n, reason)
end
function M.setAccountMoney(s, account, amount, reason)
  local a, n = check(s, account, amount)
  if not a then return false, n end
  return set(s, account, n, reason)
end
-- player.payPlayer(id, account, amount, reason): from this player to another, in one go. Both balances
-- are written in the same transaction.
function M.payPlayer(s, id, account, amount, reason)
  local other = Players.Session(id)
  if not other or other == s then return false, 'player' end
  local a, n = check(other, account, amount)
  if not a then return false, n end
  if a.balance + n > Config.MaxMoney then return false, 'maximum' end
  local ok, why = M.removeAccountMoney(s, account, amount, reason)
  if not ok then return false, why end
  M.addAccountMoney(other, account, amount, reason)
  ZEX.Saving.Link(s.record, other.record)
  return true
end
-- ZEX.ChangeMoneyByIdentifier('license:…', 'add', 'bank', 500, 'refund'): the same for an account that may be away, on
-- the character it plays. how: 'add', 'remove' or 'set'. Returns true and the new balance, or false and why: also
-- 'account' (nobody, or not this money) and 'database'. In a thread.
local METHODS = { add = 'addAccountMoney', remove = 'removeAccountMoney', set = 'setAccountMoney' }
local function after(how, balance, n)
  if how == 'set' then return n end
  if n == 0 then return nil, 'amount' end
  if how == 'add' then
    if balance + n > Config.MaxMoney then return nil, 'maximum' end
    return balance + n
  end
  if balance < n then return nil, 'money' end
  return balance - n
end
ZEX.Publish('ChangeMoneyByIdentifier', function(identifier, how, account, amount, reason)
  local n, Saving = whole(amount), ZEX.Saving
  if not METHODS[how] or not n then return false, 'amount' end
  if type(identifier) ~= 'string' or not Config.Accounts[account] then return false, 'account' end
  -- In memory: here, joining, or gone but not written yet. Away: read for this change; if they join at this moment,
  -- they get this same record.
  local r, problem = Players.Record(identifier), nil
  if not r then r, problem = Players.Fetch(identifier) end
  if not r then return false, problem end
  if r.session then
    local ok, why = M[METHODS[how]](r.session, account, n, reason)
    return ok, ok and r.accounts[account].balance or why
  end
  local balance, why = after(how, r.accounts[account].balance, n)
  if balance and write(r, account, balance, reason) ~= 0 then Saving.WriteNow(r) else Saving.Forget(r) end
  return balance ~= nil, balance or why
end)

function M.getAccountMoney(s, account)
  local a = s.record.accounts[account]
  return a and a.balance or nil
end
-- { money = 500, bank = 5000 }
function M.getAccounts(s)
  local l = {}
  for name, a in pairs(s.record.accounts) do l[name] = a.balance end
  return l
end

-- Cash.
function M.getMoney(s) return M.getAccountMoney(s, 'money') end
function M.addMoney(s, n, reason) return M.addAccountMoney(s, 'money', n, reason) end
function M.removeMoney(s, n, reason) return M.removeAccountMoney(s, 'money', n, reason) end
function M.setMoney(s, n, reason) return M.setAccountMoney(s, 'money', n, reason) end

-- The database.
table.insert(Players.OnLoad, function(r)
  local rows = ZEX.Database.Read('SELECT account, amount, rev FROM zex_money WHERE character_id = ?', { r.id })
  if not rows then return false end
  local read = {}
  for _, l in ipairs(rows) do
    read[l.account] = l
    if l.rev > r.rev then r.rev = l.rev end
  end
  r.accounts, r.moves = {}, {}
  local missing = false
  for name, setting in pairs(Config.Accounts) do
    local l = read[name]
    if l then
      r.accounts[name] = { balance = l.amount, rev = l.rev }
    else
      -- First time: the money of an old zex_core if there is some, else the start money.
      r.accounts[name] = { balance = whole(r.oldAccounts and r.oldAccounts[name]) or setting.start }
      missing = true
    end
  end
  -- Once written, the moves leave the memory.
  r.after = function()
    local left = {}
    for _, m in ipairs(r.moves) do if m[2] > r.written then left[#left + 1] = m end end
    r.moves = left
  end
  return missing and function()
    local rev = ZEX.Saving.Change(r, 0)
    for _, a in pairs(r.accounts) do a.rev = a.rev or rev end
  end or nil
end)

-- The same transaction writes the balances, the history and the data of the player: all, or nothing.
table.insert(Players.OnSave, function(r, l)
  for name, a in pairs(r.accounts) do
    if a.rev > r.written then
      l[#l + 1] = { [[INSERT INTO zex_money (character_id, account, amount, rev) VALUES (?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE amount = IF(VALUES(rev) >= rev, VALUES(amount), amount), rev = GREATEST(rev, VALUES(rev))]],
        { r.id, name, a.balance, a.rev } }
    end
  end
  for _, m in ipairs(r.moves) do
    l[#l + 1] = { 'INSERT IGNORE INTO zex_money_log (character_id, rev, created_at, account, delta, amount, reason) VALUES (?, ?, ?, ?, ?, ?, ?)', m }
  end
end)
