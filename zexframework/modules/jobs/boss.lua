-- The boss of a job: the grade written boss = true (else the highest one). Only below their own grade, and only
-- players without a job can be hired: nobody loses theirs because a boss typed a number.
--
--   ZEX.IsBoss(id)                  true or false
--   player.hire(id, grade)          into the job of the boss; grade: 0 if nil
--   player.promote(id, grade)       someone of the job, to another grade
--   player.fire(id)                 someone of the job becomes unemployed
--   player.resign()                 they leave their own job
-- They return true, or false and why: 'boss' (not a boss), 'left', 'self', 'grade' (not below theirs),
-- 'already' (already in the job), 'employed' (they have another job: they resign first), 'job' (not in the job), 'higher' (their grade is not below), 'disabled'.
local Players = ZEX.Players
local M = Players.Methods
local ON = ZEX.Module('jobs')

ZEX.Publish('IsBoss', function(src)
  local s = Players.Session(src)
  return s ~= nil and ON and s.object.job.isBoss == true
end)
function M.isBoss(s) return ZEX.IsBoss(s.src) end

-- The boss and their target, or false and why.
local function pair(s, id)
  if not ON then return nil, 'disabled' end
  if not M.isOnline(s) then return nil, 'left' end
  local me = s.object.job
  if not me.isBoss then return nil, 'boss' end
  local t = Players.Session(id)
  if not t then return nil, 'left' end
  if t == s then return nil, 'self' end
  return me, t
end
local function below(me, grade)
  grade = grade == nil and 0 or math.tointeger(tonumber(grade))
  if not grade or grade >= me.grade or not ZEX.Jobs.Exists(me.name, grade) then return nil end
  return grade
end

function M.hire(s, id, grade)
  local me, t = pair(s, id)
  if not me then return false, t end
  local n = below(me, grade)
  if not n then return false, 'grade' end
  local now = t.object.job.name
  if now == me.name then return false, 'already' end
  if now ~= 'unemployed' then return false, 'employed' end
  return M.setJob(t, me.name, n)
end

function M.promote(s, id, grade)
  local me, t = pair(s, id)
  if not me then return false, t end
  local job = t.object.job
  if job.name ~= me.name then return false, 'job' end
  if job.grade >= me.grade then return false, 'higher' end
  local n = below(me, grade)
  if not n then return false, 'grade' end
  local ok, why = M.setJob(t, me.name, n)
  if ok and not job.duty then M.setDuty(t, false) end   -- setJob starts the duty, and the pay with it
  return ok, why
end

function M.fire(s, id)
  local me, t = pair(s, id)
  if not me then return false, t end
  local job = t.object.job
  if job.name ~= me.name then return false, 'job' end
  if job.grade >= me.grade then return false, 'higher' end
  return M.setJob(t, 'unemployed', 0)
end
function M.resign(s)
  if not ON then return false, 'disabled' end
  if not M.isOnline(s) then return false, 'left' end
  if s.object.job.name == 'unemployed' then return false, 'job' end
  return M.setJob(s, 'unemployed', 0)
end

-- The commands /hire, /promote, /fire, /resign and /society.
if not ZEX.Module('commands') or not ON then return end
local T, answer, add = ZEX.Text, ZEX.Answer, ZEX.Command
local WHY = { boss = 'not_boss', grade = 'boss_grade', already = 'boss_already', employed = 'boss_employed', job = 'boss_not_yours', higher = 'boss_higher', self = 'boss_self', left = 'no_left' }

local function grade(job) return job.gradeLabel ~= job.label and ('%s, %s'):format(job.label, job.gradeLabel) or job.label end
local function boss(f)
  return function(src, args)
    if src == 0 then return answer(src, T('in_game_only'), 'error') end
    local s = Players.Session(src)
    if not s then return answer(src, T('player_loading'), 'error') end
    return f(s, args)
  end
end
local function said(s, args, ok, why, done, toThem)
  if not ok then return answer(s.src, T(WHY[why] or 'no_' .. tostring(why), GetPlayerName(args.player) or ''), 'error') end
  local job = ZEX.GetPlayer(args.player).job
  answer(s.src, T(done, GetPlayerName(args.player), grade(job)), 'success')
  ZEX.Notify(args.player, T(toThem, grade(job)), 'info')
end

local TARGET = { name = 'player', type = 'player', hint = 'player' }
local GRADE = { name = 'grade', type = 'integer', optional = true, hint = 'grade' }
-- /hire: someone close, who sees who hires them.
local CLOSE = 10.0
add('hire', boss(function(s, args)
  local a, b = ZEX.GetPlayerCoords(s.src), ZEX.GetPlayerCoords(args.player)
  if s.object.job.isBoss and args.player ~= s.src and (not a or not b or #(a - b) > CLOSE or not ZEX.SameInstance(s.src, args.player)) then return answer(s.src, T('boss_far', GetPlayerName(args.player)), 'error') end
  local ok, why = M.hire(s, args.player, args.grade)
  said(s, args, ok, why, 'hired', 'you_hired')
end), { TARGET, GRADE })
add('resign', boss(function(s)
  local label = s.object.job.label
  if not M.resign(s) then return answer(s.src, T('resign_none'), 'error') end
  answer(s.src, T('you_fired', label), 'success')
end))
add('promote', boss(function(s, args) local ok, why = M.promote(s, args.player, args.grade) said(s, args, ok, why, 'promoted', 'you_promoted') end),
  { TARGET, { name = 'grade', type = 'integer', hint = 'grade' } })
add('fire', boss(function(s, args)
  local job = ZEX.GetPlayer(args.player) and ZEX.GetPlayer(args.player).job
  local ok, why = M.fire(s, args.player)
  if not ok then return said(s, args, ok, why) end
  answer(s.src, T('fired', GetPlayerName(args.player)), 'success')
  ZEX.Notify(args.player, T('you_fired', job.label), 'info')
end), { TARGET })

if not ZEX.Module('money') then return end

-- /society: the balance. /society deposit 500, /society withdraw 500: with the bank account of the boss.
add('society', boss(function(s, args)
  local job = s.object.job
  if not job.isBoss then return answer(s.src, T('not_boss'), 'error') end
  local action, n = args.action and args.action:lower(), args.amount
  local ok, why
  if action == 'deposit' then ok, why = M.paySociety(s, job.name, 'bank', n, 'society deposit')
  elseif action == 'withdraw' then ok, why = M.receiveFromSociety(s, job.name, 'bank', n, 'society withdraw')
  elseif action then return answer(s.src, T('hint_action'), 'error') end
  if action and not ok then return answer(s.src, why == 'money' and T('not_enough') or T('no_' .. tostring(why)), 'error') end
  if action then answer(s.src, T(action == 'deposit' and 'society_deposited' or 'society_withdrawn', ZEX.FormatMoney(n)), 'success') end
  answer(s.src, T('society_balance', job.label, ZEX.FormatMoney(ZEX.GetSocietyMoney(job.name) or 0)))
end), { { name = 'action', type = 'word', optional = true, hint = 'action' }, { name = 'amount', type = 'integer', optional = true, hint = 'amount' } })
