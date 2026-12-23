-- Bills (table zex_bills): a player or a company asks a player for money; the player pays when they want,
-- from Config.BillAccount. Call the functions in a thread (they wait for the database).
--
--   ZEX.CreateBill(from, to, amount, label, society)  true, number. from: a player id, or 0 for a script
--   ZEX.PayBill(id, number)                           true
--   ZEX.GetBills(id)                                  { { id, amount, label, from, society, created } }, not paid yet
-- A refusal is false and why: 'left', 'amount', 'label', 'job', 'self', 'bill' (not theirs, or already
-- paid), 'money', 'maximum', 'database', 'disabled'.
-- A company bill goes to its account (zex_society). A bill of a player goes to their bank; if they are
-- away, they receive it when they come back.
--   zex:billCreated (number, from, to, amount, society)   zex:billPaid (number, to, amount, society)
local Players, Database, S, T = ZEX.Players, ZEX.Database, ZEX.Saving, ZEX.Text
local M = Players.Methods
local ACCOUNT = function() return Config.BillAccount end
-- Done in memory, maybe not in the database yet: a bill is paid once, and its money is given once.
local paid, given = {}, {}   -- number → true

if not (ZEX.Module('bills') and ZEX.Module('money')) then
  local function off() return false, 'disabled' end
  ZEX.Publish('CreateBill', off)
  ZEX.Publish('PayBill', off)
  ZEX.Publish('GetBills', function() return {} end)
  return
end

local function nameOf(s)
  local i = s.record.identity
  local n = ((i.firstname or '') .. ' ' .. (i.lastname or '')):gsub('^%s+', ''):gsub('%s+$', '')
  return n ~= '' and n or s.name
end
local function whole(n)
  n = type(n) == 'number' and math.tointeger(n)
  return n and n > 0 and n <= Config.MaxMoney and n or nil
end

ZEX.Publish('CreateBill', function(from, to, amount, label, society)
  local target = Players.Session(to)
  if not target or not target.record then return false, 'left' end
  local issuer = from ~= 0 and from ~= nil and Players.Session(from) or nil
  if from ~= 0 and from ~= nil and not (issuer and issuer.record) then return false, 'left' end
  if issuer == target then return false, 'self' end
  local n = whole(amount)
  if not n then return false, 'amount' end
  if type(label) ~= 'string' or label:gsub('%s', '') == '' then return false, 'label' end
  if society ~= nil and (type(society) ~= 'string' or society == 'unemployed' or not ZEX.Jobs.Exists(society)) then return false, 'job' end
  if not society and not issuer then return false, 'job' end   -- a script bills for a company
  local fromName = society and ZEX.GetJobs()[society].label or nameOf(issuer)
  local number = Database.Insert([[INSERT INTO zex_bills (character_id, from_character_id, from_name, society, amount, label, created_at, paid_out)
    VALUES (?, ?, ?, ?, ?, ?, ?, 0)]], { target.record.id, issuer and issuer.record.id or 0, ZEX.CleanText(fromName, 64), society or '', n, ZEX.CleanText(label, 128), os.time() })
  if not number then return false, 'database' end
  local text = T('bill_received', ZEX.CleanText(label, 128), ZEX.FormatMoney(n))
  if ZEX.CommandName('bills') then text = text .. ' ' .. ZEX.WithCommandNames(T('bill_see')) end
  ZEX.Notify(target.src, text, 'money', 10, ZEX.CleanText(fromName, 64))
  TriggerEvent('zex:billCreated', number, from or 0, target.src, n, society)
  return true, number
end)

ZEX.Publish('GetBills', function(id)
  local s = Players.Session(id)
  local rows = s and s.record and Database.Read([[SELECT id, from_name, society, amount, label, created_at FROM zex_bills
    WHERE character_id = ? AND paid_at IS NULL ORDER BY id]], { s.record.id }) or {}
  local l = {}
  for _, b in ipairs(rows) do
    if not paid[b.id] then
      l[#l + 1] = { id = b.id, amount = b.amount, label = b.label, from = b.from_name, society = b.society ~= '' and b.society or nil, created = b.created_at }
    end
  end
  return l
end)

-- The money of a paid bill, to the player who made it. false: gone, or their account is full.
local function give(s, b)
  if given[b.id] or not M.addAccountMoney(s, ACCOUNT(), b.amount, 'bill ' .. b.id) then return false end
  given[b.id] = true
  return true
end
-- When they come back: the bills paid meanwhile. Each one is marked in the same writing as its money.
local function payOut(s)
  local who = s.record.id
  local l = Database.Read('SELECT id, amount FROM zex_bills WHERE from_character_id = ? AND society = ? AND paid_at IS NOT NULL AND paid_out = 0',
    { who, '' })
  for _, b in ipairs(l or {}) do
    if s.record.id == who and give(s, b) then S.Also(s.record, 'UPDATE zex_bills SET paid_out = 1 WHERE id = ?', { b.id }) end
  end
end
table.insert(Players.OnClient, function(s) CreateThread(function() payOut(s) end) end)

ZEX.Publish('PayBill', function(id, number)
  local s = Players.Session(id)
  if not s then return false, 'left' end
  number = math.tointeger(tonumber(number))
  if not number then return false, 'bill' end
  local who = s.record.id
  local l = Database.Read('SELECT id, from_character_id, society, amount FROM zex_bills WHERE id = ? AND character_id = ? AND paid_at IS NULL', { number, who })
  if not l then return false, 'database' end
  local b = l[1]
  if not b or paid[number] then return false, 'bill' end
  local society = b.society ~= '' and b.society or nil
  if not M.isOnline(s) or s.record.id ~= who then return false, 'left' end
  -- From here to the writing, no pause: of two requests together, only one goes on.
  local ok, why
  if society then ok, why = M.paySociety(s, society, ACCOUNT(), b.amount, 'bill ' .. number)
  else ok, why = M.removeAccountMoney(s, ACCOUNT(), b.amount, 'bill ' .. number) end
  if not ok then return false, why end
  paid[number] = true
  local function issuer()
    for _, other in ipairs(Players.Sessions()) do if other.record.id == b.from_character_id then return other end end
  end
  local other = not society and issuer() or nil
  if other and give(other, b) then S.Link(s.record, other.record) else other = nil end
  -- The bill, the money that leaves and the money that arrives: one transaction, all or nothing.
  S.Also(s.record, 'UPDATE zex_bills SET paid_at = ?, paid_out = ? WHERE id = ? AND paid_at IS NULL', { os.time(), (society or other) and 1 or 0, number })
  S.WriteNow(s.record)
  if not society and not given[number] and issuer() then payOut(issuer()) end   -- they came back meanwhile
  TriggerEvent('zex:billPaid', number, s.src, b.amount, society)
  return true
end)

-- /bills and /paybill.
if not ZEX.Module('commands') then return end
local answer, add = ZEX.Answer, ZEX.Command
local function inGame(f)
  return function(src, args)
    if src == 0 then return answer(src, T('in_game_only'), 'error') end
    return f(src, args)
  end
end
add('bills', inGame(function(src)
  local l = ZEX.GetBills(src)
  if #l == 0 then return answer(src, T('bills_none')) end
  for i = 1, math.min(#l, 5) do
    local b = l[i]
    answer(src, T('bill_line', b.id, b.label, ZEX.FormatMoney(b.amount), b.from))
  end
end))
add('paybill', inGame(function(src, args)
  local ok, why = ZEX.PayBill(src, args.bill)
  if ok then return answer(src, T('bill_paid'), 'success') end
  answer(src, why == 'bill' and T('bill_unknown') or why == 'money' and T('not_enough') or T('no_' .. tostring(why)), 'error')
end), { { name = 'bill', type = 'integer', hint = 'bill' } })
