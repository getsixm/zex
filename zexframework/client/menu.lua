-- Two questions for the player: an amount, a choice in a list. ZEX has no menu: the one of your server shows them, once a
-- script of yours has plugged it (README.md, "Your own menu"). Without one, HasMenu is false and nothing opens.
--
--   ZEX.HasMenu('amount')   'choice', or nothing: both
--   local amount, reason = ZEX.AskAmount({ title = 'Amount to withdraw', ok = 'Withdraw', have = 5300 })
--   local line, number = ZEX.AskChoice({ title = 'Take', list = { { label = 'Water', count = 3 }, 'Bread' } })
-- They wait for the player: call them in a thread. Without an answer: nil, and why ('menu', 'busy', 'closed', 'wrong', 'empty').
local LONG, SILENT = 120000, 2   -- milliseconds without an answer: closed. So many times in a row: this menu is no longer asked
local plugged = {}               -- 'amount', 'choice' → { owner, show, close, silent }
local open                       -- the question on the screen: { menu, by = the resource that asks, answer = a promise }

local function menuOf(kind)
  local m = plugged[kind]
  return m and GetResourceState(m.owner) == 'started' and m or nil
end
ZEX.Publish('HasMenu', function(kind)
  if kind ~= nil then return menuOf(kind) ~= nil end
  return menuOf('amount') ~= nil and menuOf('choice') ~= nil
end)

-- The menu of the server: ZEX.SetMenu({ amount = function(q, answer) … end, choice = function(q, answer) … end, close = function() … end })
ZEX.Publish('SetMenu', function(m)
  local owner = GetInvokingResource() or GetCurrentResourceName()
  if type(m) ~= 'table' or not (m.amount or m.choice) then error('ZEX.SetMenu: write { amount = function(question, answer) end, choice = function(question, answer) end }', 3) end
  for _, kind in ipairs({ 'amount', 'choice' }) do
    local other = menuOf(kind)
    if m[kind] and other and other.owner ~= owner then
      print(('^3zexframework: %s already shows this question (%s), the one of %s is not used.^7'):format(other.owner, kind, owner))
    elseif m[kind] then plugged[kind] = { owner = owner, show = m[kind], close = m.close, silent = 0 } end
  end
end)

local function unplug(menu, why)
  for kind, m in pairs(plugged) do if m == menu then plugged[kind] = nil end end
  print(('^3zexframework: the menu of %s %s. ZEX does without it until it starts again.^7'):format(menu.owner, why))
end

local function text(v) if v ~= nil then return tostring(v) end end

-- given: what the menu answered; nil: it had to close.
local function finish(q, given)
  if open ~= q then return end
  open = nil
  if not given and q.menu.close and GetResourceState(q.menu.owner) == 'started' then pcall(q.menu.close) end
  q.answer:resolve(given or false)
end
local function unanswered(q)
  q.menu.silent = q.menu.silent + 1
  if q.menu.silent >= SILENT then unplug(q.menu, 'does not answer') end
  finish(q)
end

-- Down or handcuffed: no question. condition: what the script adds to it.
local function able(o)
  if ZEX.IsDead() or ZEX.IsCuffed and ZEX.IsCuffed() then return false end
  if not o.condition then return true end
  local ok, yes = pcall(o.condition)
  return ok and yes and true or false
end

local function ask(kind, o, question, caller)
  local menu, by = menuOf(kind), text(o.owner) or caller
  if not menu then return nil, 'menu' end
  if open then   -- the same script asks again: its player did not see the first one
    if IsNuiFocused() or open.by ~= by then return nil, 'busy' end
    unanswered(open)
  end
  local stop = GetGameTimer() + 500   -- the question before has just closed: the mouse comes back a moment later
  while IsNuiFocused() and GetGameTimer() < stop do Wait(50) end
  if open or menuOf(kind) ~= menu or IsNuiFocused() or IsPauseMenuActive() or not able(o) then return nil, 'busy' end
  local mine = { menu = menu, by = by, answer = promise.new() }
  open = mine
  question.lang = ZEX.GetLanguage()
  CreateThread(function()
    local ok, problem = pcall(menu.show, question, function(...)
      if open ~= mine then return end
      menu.silent = 0
      finish(mine, table.pack(...))
    end)
    if ok then return end
    unplug(menu, 'has a problem: ' .. tostring(problem))
    finish(mine)
  end)
  CreateThread(function()   -- only while it is open
    local last = GetGameTimer() + LONG
    while open == mine do
      Wait(250)
      if open ~= mine then return end
      if not able(o) then finish(mine) elseif GetGameTimer() >= last then unanswered(mine) end
    end
  end)
  local given = Citizen.Await(mine.answer)
  if not given or given[1] == nil then return nil, 'closed' end
  return given
end
local function caller() return GetInvokingResource() or GetCurrentResourceName() end

-- title. Optional: ok, the text of the button; note, a line under the title; icon; have, the most they can write;
-- count = true, things and not money; reason, the title of a second field, which must be filled; condition, a function:
-- no longer true, it closes; owner = GetCurrentResourceName(), in the action of a target: else its name is the one of the target. Returns the amount and the reason.
ZEX.Publish('AskAmount', function(o)
  if type(o) ~= 'table' then error("ZEX.AskAmount: write { title = 'Amount to withdraw' }", 3) end
  local given, why = ask('amount', o, { title = text(o.title) or '', ok = text(o.ok) or 'OK', note = text(o.note), icon = text(o.icon), have = tonumber(o.have),
    count = o.count and true or false, reason = text(o.reason) }, caller())
  if not given then return nil, why end
  local n, reason = math.tointeger(tonumber(given[1])), type(given[2]) == 'string' and given[2] or ''
  if not n or n < 1 or o.have and n > o.have or o.reason and not reason:find('%S') then return nil, 'wrong' end
  return n, reason
end)

-- title, list: the lines, each one a text or { label, count, note, icon }. Returns the line as it was given, and its number.
ZEX.Publish('AskChoice', function(o)
  if type(o) ~= 'table' or type(o.list) ~= 'table' then error("ZEX.AskChoice: write { title = 'Take', list = { 'Water', 'Bread' } }", 3) end
  if #o.list == 0 then return nil, 'empty' end
  local lines = {}   -- the menu gets the texts, never what else the script put in the line
  for i, l in ipairs(o.list) do
    if type(l) ~= 'table' then l = { label = l } end
    lines[i] = { label = text(l.label) or '', count = tonumber(l.count), note = text(l.note), icon = text(l.icon) }
  end
  local given, why = ask('choice', o, { title = text(o.title) or '', note = text(o.note), icon = text(o.icon), list = lines }, caller())
  if not given then return nil, why end
  local n = math.tointeger(tonumber(given[1]))
  if not n or not lines[n] then return nil, 'wrong' end
  return o.list[n], n
end)

AddEventHandler('onClientResourceStop', function(name)
  for kind, m in pairs(plugged) do if m.owner == name then plugged[kind] = nil end end
  if open and (open.menu.owner == name or open.by == name) then finish(open) end
end)
